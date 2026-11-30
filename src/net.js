// Multiplayer session for 2–4 phones. One phone hosts and owns the world (AI
// riders, the start, the shared clock); every phone owns its own rider. Riders
// travel as small records; blows travel as events to the phone that owns the
// victim. The link underneath is pluggable: Bluetooth through the Android app,
// or a BroadcastChannel between browser tabs for testing.
import { RIVALS } from './config.js';

const now = () => performance.now() / 1000;
const SNAP = 1 / 12, STATE = 1 / 15, MAX_PLAYERS = 4, GRID = 10;
const SKINS = ['#c99672', '#8d5a3c', '#e0b089', '#5d3b28'];

// ------------------------------------------------------------- transports
// A transport delivers lines of text between the host (peer 0 from a client's
// side) and up to three clients (peers 1–3 from the host's side).
//   start(role)  connect(address)  send(peer, line)  poll() -> [[kind, peer, text]]  close()
// kinds: open, close, msg, device ("address|name|paired"), state, error

class BtTransport {
  constructor() { this.n = window.RRNative; }
  start(role) { this.role = role; if (role === 'host') this.n.btHost(); else this.n.btScan(); }
  scan() { this.n.btScan(); }
  connect(address) { this.n.btConnect(address); }
  send(peer, line) { this.n.btSend(peer, line); }
  poll() {
    const s = this.n.btPoll(); if (!s) return [];
    return s.split('\n').map((l) => { const i = l.indexOf('|'), j = l.indexOf('|', i + 1); return [l.slice(0, i), +l.slice(i + 1, j), l.slice(j + 1)]; });
  }
  close() { this.n.btClose(); }
}

class LocalTransport {
  constructor() {
    this.q = []; this.uid = Math.random().toString(36).slice(2); this.peers = {}; this.up = false;
    this.ch = new BroadcastChannel('redline-riot-mp'); this.ch.onmessage = (e) => this._on(e.data);
  }
  start(role) {
    this.role = role;
    if (role === 'host') { this.q.push(['state', -1, 'hosting']); return; }
    const hello = () => this.ch.postMessage({ k: 'join', from: this.uid });
    this.q.push(['state', -1, 'connecting']); hello(); this.timer = setInterval(hello, 300);
  }
  _peerOf(uid) { for (const id in this.peers) if (this.peers[id] === uid) return +id; return 0; }
  _on(m) {
    if (this.role === 'host') {
      if (m.k === 'join') {
        if (this._peerOf(m.from)) { this.ch.postMessage({ k: 'ack', to: m.from }); return; }
        let id = 1; while (this.peers[id]) id++;
        if (id > 3) return;
        this.peers[id] = m.from; this.ch.postMessage({ k: 'ack', to: m.from }); this.q.push(['open', id, 'Tab ' + id]);
      } else if (m.k === 'd' && m.to === 'host') { const id = this._peerOf(m.from); if (id) this.q.push(['msg', id, m.d]); }
      else if (m.k === 'bye') { const id = this._peerOf(m.from); if (id) { delete this.peers[id]; this.q.push(['close', id, '']); } }
    } else if (m.k === 'ack' && m.to === this.uid) { if (!this.up) { this.up = true; clearInterval(this.timer); this.q.push(['open', 0, 'Host']); } }
    else if (m.k === 'd' && m.to === this.uid) this.q.push(['msg', 0, m.d]);
    else if (m.k === 'hostbye' && this.up) { this.up = false; this.q.push(['close', 0, '']); }
  }
  scan() {}
  connect() {}
  send(peer, line) {
    if (this.role === 'host') { for (const id in this.peers) if (peer < 0 || +id === peer) this.ch.postMessage({ k: 'd', to: this.peers[id], d: line }); }
    else this.ch.postMessage({ k: 'd', to: 'host', from: this.uid, d: line });
  }
  drop(peer) { delete this.peers[peer]; }
  poll() { const q = this.q; this.q = []; return q; }
  close() { clearInterval(this.timer); try { this.ch.postMessage(this.role === 'host' ? { k: 'hostbye' } : { k: 'bye', from: this.uid }); this.ch.close(); } catch (_) { /* already closed */ } }
}

export const hasBluetooth = () => typeof window !== 'undefined' && !!window.RRNative;
export function makeTransport(kind) {
  if (kind === 'bt') return hasBluetooth() ? new BtTransport() : null;
  if (kind === 'local') return typeof BroadcastChannel === 'undefined' ? null : new LocalTransport();
  return null;
}

const STATUS = {
  hosting: 'Waiting for riders to join', scanning: 'Searching for a host nearby', scandone: 'Search finished', connecting: 'Connecting',
  off: 'Bluetooth is switched off', denied: 'Bluetooth permission was not granted', none: 'This phone has no Bluetooth',
};

// ---------------------------------------------------------------- session
export class Session {
  constructor(game, tr, role, address) {
    this.g = game; this.tr = tr; this.host = role === 'host';
    this.stage = 'lobby';            // lobby -> loading -> race
    this.players = [];               // { id, peer, name, bike, skin, ready }
    this.myId = this.host ? 0 : -1; this.linked = this.host; this.devices = []; this.status = ''; this.level = game.sel.track;
    this.offset = 0; this.rtt = 9; this.pingT = 0; this.sendT = 0; this.loadT = 0; this.closed = false;
    if (this.host) this.players.push({ id: 0, peer: -1, name: this._name(0), bike: game.sel.bike, skin: SKINS[0], ready: false });
    tr.start(role);
    if (!this.host && address) tr.connect(address);
    this._ui();
  }

  _name(id) { const n = (this.g.save.name || '').trim().slice(0, 10); return n || 'RIDER ' + (id + 1); }
  time() { return now() + this.offset; }
  _ui() { this.g.hud.lobby(this); }
  _send(peer, m) { this.tr.send(peer, JSON.stringify(m)); }
  _player(peer) { return this.players.find((p) => p.peer === peer); }
  _peerOfId(id) { const p = this.players.find((q) => q.id === id); return p ? p.peer : -2; }

  // -------------------------------------------------------------- lobby
  scan() { this.devices = []; this.tr.scan(); this._ui(); }
  join(address) { this.status = 'Connecting'; this.tr.connect(address); this._ui(); }
  setLevel(i) { if (this.host && this.stage === 'lobby') { this.level = i; this._lobby(); } }

  _lobby() {
    const list = this.players.map((p) => ({ id: p.id, name: p.name, bike: p.bike }));
    for (const p of this.players) if (p.peer >= 0) this._send(p.peer, ['lob', list, this.level, p.id]);
    this._ui();
  }

  // Host: build the roster and tell everyone to load the level.
  start() {
    if (!this.host || this.players.length < 2 || this.stage === 'loading') return;
    this.stage = 'loading'; this.loadT = now();
    const roster = this.players.map((p) => ({ id: p.id, human: true, name: p.name, bike: p.bike, skin: p.skin }));
    for (let k = 0; roster.length < GRID; k++) roster.push({ id: MAX_PLAYERS + k, human: false, rival: k % RIVALS.length });
    for (const p of this.players) { p.ready = false; if (p.peer >= 0) this._send(p.peer, ['load', this.level, roster]); }
    this.g.mpLoad({ roster, me: 0, host: true, level: this.level }, () => { this.players[0].ready = true; });
  }

  _go() {
    const t0 = this.time() + 0.7;
    this.stage = 'race'; this.sendT = 0;
    for (const p of this.players) if (p.peer >= 0) this._send(p.peer, ['go', t0]);
    this.g.mpGo(t0);
  }

  // ---------------------------------------------------------------- race
  // The blow lands on a rider another phone owns: route it there.
  sendHit(byId, toId, h, snatch) {
    const m = ['hit', byId, toId, Math.round(h.dmg * 10) / 10, h.side, h.push, h.kick ? 1 : 0, h.weapon || 0, h.lethal ? 1 : 0, snatch || 0];
    if (this.host) { const peer = this._peerOfId(toId); if (peer >= 0) this._send(peer, m); } else this._send(0, m);
  }
  sendCredit(toId, victimId, dead) {
    const m = ['cr', toId, victimId, dead ? 1 : 0];
    if (this.host) { const peer = this._peerOfId(toId); if (peer >= 0) this._send(peer, m); } else this._send(0, m);
  }
  _hit(m) { this.g.mpHit(m[1], m[2], { dmg: m[3], side: m[4], push: m[5], kick: !!m[6], weapon: m[7] || null, lethal: !!m[8] }, m[9] || null); }

  _onHost(peer, m) {
    const g = this.g, k = m[0], pl = this._player(peer);
    if (k === 'hi') {
      if (pl) return;
      if (this.stage !== 'lobby' || this.players.length >= MAX_PLAYERS) { this._send(peer, ['no', this.stage !== 'lobby' ? 'That race has already started' : 'That race is full']); return; }
      let id = 1; while (this.players.some((p) => p.id === id)) id++;
      this.players.push({ id, peer, name: String(m[1] || '').slice(0, 10) || 'RIDER ' + (id + 1), bike: m[2] | 0, skin: SKINS[id], ready: false });
      this._lobby();
    } else if (k === 'p') this._send(peer, ['q', m[1], this.time()]);
    else if (!pl) return;
    else if (k === 'rdy') pl.ready = true;
    else if (k === 'st') { const b = g.byId && g.byId[pl.id]; if (b && b.remote && m[2][0] === pl.id) b.applyNet(m[2], m[1]); }
    else if (k === 'hit') {
      if (m[1] !== pl.id) return;
      const peer2 = this._peerOfId(m[2]);
      if (peer2 >= 0) this._send(peer2, m); else this._hit(m);
    } else if (k === 'cr') { if (m[1] === 0) g.mpCredit(m[2], !!m[3]); else { const peer2 = this._peerOfId(m[1]); if (peer2 >= 0) this._send(peer2, m); } }
    else if (k === 'bye') this._gone(peer);
  }

  _onClient(m) {
    const g = this.g, k = m[0];
    if (k === 'lob') { this.players = m[1]; this.level = m[2]; this.myId = m[3]; this.stage = 'lobby'; this.status = ''; this._ui(); }
    else if (k === 'q') {
      const t = now(), rtt = t - m[1];
      if (rtt <= this.rtt * 1.5) { if (rtt < this.rtt) this.rtt = rtt; this.offset = m[2] + rtt / 2 - t; }
    } else if (k === 'load') {
      this.stage = 'loading'; this.level = m[1];
      g.mpLoad({ roster: m[2], me: this.myId, host: false, level: m[1] }, () => this._send(0, ['rdy']));
    } else if (k === 'go') { this.stage = 'race'; this.sendT = 0; g.mpGo(m[1]); }
    else if (k === 'sn') { if (g.byId && this.stage === 'race') for (const r of m[2]) { const b = g.byId[r[0]]; if (b && b.remote) b.applyNet(r, m[1]); } }
    else if (k === 'hit') this._hit(m);
    else if (k === 'cr') g.mpCredit(m[2], !!m[3]);
    else if (k === 'no' || k === 'end') this._ended(m[1]);
  }

  _gone(peer) {
    const pl = this._player(peer); if (!pl) return;
    this.players = this.players.filter((p) => p !== pl);
    if (this.tr.drop) this.tr.drop(peer);
    const b = this.g.mp && this.g.byId && this.g.byId[pl.id];
    if (b) { b.out = true; this.g.hud.message(pl.name.toUpperCase() + ' LEFT THE RACE', 'warn'); }
    if (this.stage === 'lobby') this._lobby();
  }

  _ended(text) {
    if (this.closed) return;
    this.closed = true; this.tr.close();
    this.g.mpEnded(text || 'The race was closed');
  }

  update() {
    if (this.closed) return;
    const g = this.g, t = now();
    for (const [kind, peer, text] of this.tr.poll()) {
      if (kind === 'msg') {
        let m; try { m = JSON.parse(text); } catch (_) { continue; }
        if (!Array.isArray(m)) continue;
        if (this.host) this._onHost(peer, m); else this._onClient(m);
      } else if (kind === 'open') {
        if (!this.host) { this.linked = true; this.status = 'Joined — waiting for the host'; this._send(0, ['hi', this._name(1), g.sel.bike]); this.pingT = 0; this._ui(); }
      } else if (kind === 'close') {
        if (this.host) this._gone(peer); else { this._ended(this.linked ? 'The host left the race' : 'Could not reach the host'); return; }
      } else if (kind === 'device') {
        const [address, name, paired] = text.split('|');
        if (!this.devices.some((d) => d.address === address)) { this.devices.push({ address, name: name || address, paired: paired === '1' }); this._ui(); }
      } else if (kind === 'state') { this.status = STATUS[text] || text; this._ui(); }
      else if (kind === 'error') { this.status = text; this._ui(); }
      if (this.closed) return;
    }
    if (!this.host) {
      // keep the clock offset fresh; ping faster before the race than during it
      if (this.linked && t - this.pingT > (this.stage === 'race' ? 2 : 0.4)) { this.pingT = t; this.rtt *= 1.02; this._send(0, ['p', t]); }
      if (this.stage === 'race' && g.mp && g.mp.live && t - this.sendT > STATE) { this.sendT = t; this._send(0, ['st', this.time(), g.player.rec()]); }
      return;
    }
    if (this.stage === 'loading' && g.mp && (this.players.every((p) => p.ready) || (this.players[0].ready && t - this.loadT > 25))) {
      for (const p of this.players.filter((q) => !q.ready)) this._gone(p.peer);     // too slow to load: race without them
      this._go();
    }
    if (this.stage === 'race' && g.mp && g.mp.live && t - this.sendT > SNAP) {
      this.sendT = t;
      const st = this.time(), recs = g.bikers.map((b) => b.rec());
      for (const p of this.players) if (p.peer >= 0) this._send(p.peer, ['sn', st, recs.filter((r) => r[0] !== p.id)]);
    }
  }

  close() {
    if (this.closed) return;
    this.closed = true;
    try { if (this.host) this._send(-1, ['end', 'The host closed the race']); else if (this.linked) this._send(0, ['bye']); } catch (_) { /* link already down */ }
    this.tr.close();
  }
}
