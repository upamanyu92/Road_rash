// Redline Riot — game loop, race rules, camera and glue.
import * as THREE from 'three';
import { TRACKS, BIKES, RIVALS, PRIZES, WEAPONS, PERKS, perksFor, rivalWeapon } from './config.js';
import { clamp, lerp, damp } from './util.js';
import { Track, World, RH, SH, START_S } from './track.js';
import { Atmosphere } from './sky.js';
import { Particles, PostFX } from './effects.js';
import { AudioSys } from './audio.js';
import { Input } from './input.js';
import { Hud, ordinal, money } from './hud.js';
import { Biker } from './bikers.js';
import { Traffic } from './traffic.js';
import { setNight, setGfx } from './models.js';
import { Grass } from './grass.js';
import { Session, makeTransport } from './net.js';
import { cleanCtl } from './controls.js';

const QUALITY = {
  low: { post: false, shadow: 0, pr: 1.0, msaa: 0, blurTaps: 1, cloudOct: 3, particles: 240, rain: 900, view: 900, grass: 0, atlas: 1024, road: 1024 },
  medium: { post: true, shadow: 1024, pr: 1.25, msaa: 2, blurTaps: 5, cloudOct: 4, particles: 420, rain: 1600, view: 1200, grass: 4500, atlas: 1024, road: 1024 },
  high: { post: true, shadow: 2048, pr: 1.5, msaa: 4, blurTaps: 8, cloudOct: 5, particles: 700, rain: 2600, view: 1500, grass: 14000, atlas: 2048, road: 2048 },
  ultra: { post: true, shadow: 4096, pr: 2.0, msaa: 4, blurTaps: 12, cloudOct: 5, particles: 900, rain: 3600, view: 1800, grass: 24000, atlas: 2048, road: 2048 },
};
// Phones are fill-rate bound (a 1.5x pixel ratio on a 3x display plus 4x MSAA, HDR targets, 8-tap blur and a 2048 shadow map
// is several times the pixel work of a console-style mobile racer), so touch devices get a leaner copy of each tier.
const MOBILE = {
  medium: { pr: 1.0, msaa: 0, blurTaps: 3, shadow: 0, grass: 2500, view: 1000, rain: 1200, particles: 300 },
  high: { pr: 1.0, msaa: 2, blurTaps: 4, shadow: 1024, grass: 5000, view: 1200, rain: 1600, particles: 420 },
  ultra: { pr: 1.35, msaa: 2, blurTaps: 6, shadow: 2048, grass: 10000, view: 1500, rain: 2400, particles: 600 },
};
const Q_ORDER = ['auto', 'low', 'medium', 'high', 'ultra'];
const SAVE_KEY = 'redline-riot-v1';

function loadSave() {
  const d = { cash: 0, bikes: [true], bike: 0, track: 0, best: {}, quality: 'auto', muted: false, music: true, weapons: {}, weapon: null, autoGas: false, name: '' };
  try { const s = JSON.parse(localStorage.getItem(SAVE_KEY)); if (s && typeof s === 'object') Object.assign(d, s); } catch (_) { /* storage unavailable */ }
  if (!Array.isArray(d.bikes)) d.bikes = [true];
  while (d.bikes.length < BIKES.length) d.bikes.push(false);
  if (!d.best || typeof d.best !== 'object') d.best = {};
  if (typeof d.cleared !== 'number') {       // a save from before levels existed: count the routes already finished on the podium
    let c = 0; while (c < 4 && d.best[TRACKS[c].id] && d.best[TRACKS[c].id] <= 3) c++;
    d.cleared = c;
  }
  d.cleared = clamp(d.cleared | 0, 0, TRACKS.length);
  if (!d.weapons || typeof d.weapons !== 'object') d.weapons = {};
  if (d.weapon && !d.weapons[d.weapon]) d.weapon = null;
  d.ctl = cleanCtl(d.ctl);
  return d;
}
// leathers for the people in a multiplayer race, by seat
const SEATS = [
  { jacket: '#e6e6e8', helmet: '#f2f2f2', number: 7 }, { jacket: '#ffd23a', helmet: '#1a1a1c', number: 21 },
  { jacket: '#39c6ff', helmet: '#f2f2f2', number: 44 }, { jacket: '#ff5fa2', helmet: '#1a1a1c', number: 99 },
];

const A = {}, B = {}, TT = {};
const _v = new THREE.Vector3(), _tp = new THREE.Vector3(), _tl = new THREE.Vector3(), _f = new THREE.Vector3(), _r = new THREE.Vector3();

class Game {
  constructor() {
    this.canvas = document.getElementById('gl');
    this.save = loadSave();
    this.input = new Input(); this.audio = new AudioSys();
    this.audio.muted = !!this.save.muted; this.audio.musicOn = this.save.music !== false;
    let urlQ = null; try { urlQ = new URLSearchParams(location.search).get('q'); } catch (_) { /* ignore */ }
    this.qName = QUALITY[urlQ] ? urlQ : (Q_ORDER.includes(this.save.quality) ? this.save.quality : 'auto');
    this.perks = perksFor(this.save.cleared);
    this.sel = { track: clamp(this.save.track | 0, 0, Math.min(this.save.cleared, TRACKS.length - 1)), bike: this.save.bikes[this.save.bike] ? this.save.bike : 0, weapon: this.save.weapon };
    this.input.autoGas = !!this.save.autoGas;
    this.net = null; this.mp = null; this.clockFn = null; this.humans = [];
    this.hud = new Hud(this);

    let r;
    try { r = this.renderer = new THREE.WebGLRenderer({ canvas: this.canvas, antialias: false, powerPreference: 'high-performance', stencil: false }); }
    catch (e) { this.hud.loading(true, 'THIS BROWSER COULD NOT START WEBGL 2'); throw e; }
    r.toneMapping = THREE.ACESFilmicToneMapping; r.shadowMap.type = THREE.PCFSoftShadowMap;
    this.camera = new THREE.PerspectiveCamera(62, 1, 0.3, 9000);
    this.camPos = new THREE.Vector3(); this.camLook = new THREE.Vector3(); this.camSnap = true;
    this.timeU = { value: 0 }; this.time = 0; this.phase = 'boot'; this.paused = false;
    this.camMode = 0; this.camX = 0; this.orbit = 2.4; this.shakeAmt = 0; this.hitFx = 0; this.slowmo = 0; this.hitStop = 0; this.fov = 62; this.fade = 0;
    this.dynScale = 1; this.dynHold = 0; this.ftAvg = 1 / 60; this.dynT = 0; this.bikers = [];
    this._applyQuality();
    addEventListener('resize', () => this.resize());
    document.addEventListener('visibilitychange', () => {
      if (document.hidden && !this.mp && (this.phase === 'race' || this.phase === 'countdown') && !this.paused) this.togglePause();
      const ctx = this.audio.ctx;      // stop the synthesiser while the page is in the background
      if (ctx) { if (document.hidden) ctx.suspend().catch(() => {}); else ctx.resume().catch(() => {}); }
    });
    this.canvas.addEventListener('webglcontextlost', (e) => e.preventDefault());
    this.load(this.sel.track, () => this.toMenu());
    this.last = performance.now() / 1000;
    requestAnimationFrame((t) => this.loop(t));
  }

  _applyQuality() {
    const name = this.qName === 'auto' ? (this.input.isTouch ? 'medium' : 'high') : this.qName;
    this.q = this.input.isTouch && MOBILE[name] ? { ...QUALITY[name], ...MOBILE[name] } : QUALITY[name];
    setGfx(this.q);
    if (this.post) this.post.dispose();
    this.post = new PostFX(this.renderer, this.q);
    this.renderer.shadowMap.enabled = this.q.shadow > 0;
    this.dynScale = 1; this.resize();
  }

  resize() {
    const el = document.getElementById('app'), w = Math.max(1, el.clientWidth), h = Math.max(1, el.clientHeight);
    const pr = Math.min(window.devicePixelRatio || 1, this.q.pr) * this.dynScale;
    this.renderer.setPixelRatio(pr); this.renderer.setSize(w, h, false);
    this.post.setSize(w, h, pr);
    this.camera.aspect = w / h; this.camera.updateProjectionMatrix();
    this.vw = w; this.vh = h;
  }

  // ------------------------------------------------------------ world
  load(i, cb) {
    this.phase = 'boot';
    this.hud.loading(true, 'BUILDING ' + TRACKS[i].name.toUpperCase());
    setTimeout(() => { this.build(i); this.hud.loading(false); if (cb) cb(); }, 80);
  }

  build(i) {
    if (this.scene) {
      for (const b of this.bikers) b.dispose();
      this.traffic.dispose(); this.world.dispose(); this.atmo.dispose(); if (this.grass) this.grass.dispose();
      this.fx.soft.geo.dispose(); this.fx.soft.mat.dispose(); this.fx.add.geo.dispose(); this.fx.add.mat.dispose();
    }
    const def = this.def = TRACKS[i], scene = this.scene = new THREE.Scene();
    this.track = new Track(def);
    this.world = new World(this.track, { timeU: this.timeU, q: this.q }); scene.add(this.world.group);
    this.grass = null;
    if (this.q.grass && !def.city) { this.grass = new Grass(this.track, this.world.mat.veg.map, this.q.grass, this.timeU); scene.add(this.grass.mesh); }
    setNight(!!def.night, !!def.wet);
    const pal = this.track.pal.grass, gc = new THREE.Color(pal[0], pal[1], pal[2]).multiplyScalar(def.night ? 0.06 : 1.5);
    this.atmo = new Atmosphere(def, this.renderer, scene, this.q, gc);
    this.atmo.onThunder = () => this.audio.thunder();
    this.renderer.toneMappingExposure = def.exposure;
    this.fx = new Particles(scene, this.q, def.dust, def.night);
    this.post.setScene(scene, this.camera, def);
    this.headlight = null;
    if (def.night) { const h = this.headlight = new THREE.SpotLight(0xfff0d8, 3200, 170, 0.52, 0.8, 1.7); scene.add(h, h.target); }
    const bike = BIKES[this.sel.bike], pk = this.perks, mp = this.mp;
    const me = { isPlayer: true, name: 'YOU', number: 7, color: bike.color, jacket: '#e6e6e8', helmet: '#f2f2f2', vmax: bike.vmax, accel: bike.accel, handling: bike.handling,
      health: 100 + pk.hp, armor: pk.armor, nitroCap: pk.nitro, id: 0 };
    const ai = (r, k, id, remote) => new Biker(this, { name: r.name, number: r.number, color: r.color, helmet: r.helmet, build: r.build, skin: r.skin, id, remote,
      aggr: Math.min(1.25, r.aggr * def.rivalAggr), weapon: rivalWeapon(def, k), health: def.rivalHealth,
      vmax: lerp(def.rivals[0], def.rivals[1], (r.skill - 0.88) / 0.12), accel: 10.5 + (r.skill - 0.88) * 30 + def.rivalAccel });
    this.cops = [];
    if (mp) {
      // same roster on every phone: people first, then AI to fill the grid
      this.rivals = []; this.byId = {};
      for (const r of mp.roster) {
        let b;
        if (r.id === mp.myId) b = this.player = new Biker(this, { ...me, ...SEATS[r.id], id: r.id, name: r.name });
        else if (r.human) b = new Biker(this, { human: true, remote: true, id: r.id, name: r.name, ...SEATS[r.id], color: BIKES[r.bike].color, vmax: BIKES[r.bike].vmax, accel: 1, skin: r.skin });
        else b = ai(RIVALS[r.rival], r.rival, r.id, !mp.host);
        if (b !== this.player) this.rivals.push(b);
        this.byId[r.id] = b;
      }
    } else {
      this.player = new Biker(this, me);
      this.rivals = RIVALS.map((r, k) => ai(r, k, k + 1, false));
      for (let k = 0; k < def.cops; k++) this.cops.push(new Biker(this, { isCop: true, name: 'Officer', color: '#f4f4f4', jacket: '#16244c', helmet: '#f4f4f4', vmax: 70, accel: 20, aggr: 1, weapon: 'baton', health: 130, id: 20 + k }));
    }
    this.bikers = [this.player, ...this.rivals, ...this.cops];
    this.humans = this.bikers.filter((b) => b.human);
    this.traffic = new Traffic(this);
    this.gridReset();
    this.camSnap = true;
  }

  gridReset() {
    // fastest AI at the front, people at the back; every phone sorts the same way
    const order = [this.player, ...this.rivals].sort((a, b) => (a.human ? 1 : 0) - (b.human ? 1 : 0) || (a.human ? a.id - b.id : b.vmax - a.vmax || a.id - b.id));
    const first = 10 - order.length;
    order.forEach((r, k) => { const idx = first + k; r.reset(START_S + (9 - idx) * 4.6, idx % 2 ? 1.9 : -1.9); if (r !== this.player) r.setWeapon(r.o.weapon || null); });
    const w = this.save.weapon;
    this.player.setWeapon(w && this.save.weapons[w] ? w : null); this.applyBike();
    for (const c of this.cops) { c.reset(0, 0); c.out = true; c.model.root.visible = false; }
    this.traffic.reset(); this.fx.clear();
    this.finishOrder = []; this.copDist = -1; this.raceClock = 0; this.sector = 0; this.sectorT0 = 0; this.splits = []; this.towerT = 0; this.raceT = 0;
    this.world.setStartLights(0); this.raceCash = 0; this.copIdx = 0; this.bustT = 0; this.endKind = null; this.airBonus = 0;
    this.stats = { takedowns: 0, cops: 0, near: 0, crashes: 0 };
    this.slowmo = 0; this.hitStop = 0; this.hitFx = 0; this.shakeAmt = 0; this.camX = this.player.x; this.killer = null;
  }

  applyBike() {
    const b = BIKES[this.sel.bike], p = this.player, pk = this.perks;
    p.vmax = b.vmax; p.accel = b.accel; p.handling = b.handling * (1 + pk.grip); p.model.paint.color.set(b.color);
    p.maxHealth = 100 + pk.hp; p.health = p.maxHealth; p.armor = pk.armor; p.nitroCap = 1 + pk.nitro;
  }

  // Synchronised clock in seconds: the host's clock in multiplayer, the local one otherwise.
  clock() { return this.clockFn ? this.clockFn() : this.net ? this.net.time() : performance.now() / 1000; }
  // True while riders are being simulated (in multiplayer the world keeps running after you finish).
  get racing() { return this.phase === 'race' || !!(this.mp && this.mp.live); }
  // Who an AI rider should measure itself against: the nearest person still racing.
  targetFor(b) {
    let best = this.player, bd = 1e9;
    if (this.mp) for (const h of this.humans) { if (h.out || h.dead || h.finished) continue; const d = Math.abs(h.s - b.s); if (d < bd) { bd = d; best = h; } }
    return best;
  }

  groundY(T, x) {
    const ax = Math.abs(x);
    if (ax <= RH) return T.y + T.ry * x;
    const e = T.y + T.ry * Math.sign(x) * RH;
    if (this.def.city) return e + 0.16;
    const th = this.track.heightAt(T.x + T.rx * x, T.z + T.rz * x);
    return ax >= SH ? th : lerp(e, th, (ax - RH) / (SH - RH));
  }

  // ------------------------------------------------------------- menu
  toMenu() {
    this.phase = 'menu'; this.paused = false;
    this.gridReset();
    this.hud.show('menu', true); this.hud.show('hud', false); this.hud.show('touch', false); this.hud.show('results', false); this.hud.show('pause', false);
    if (this.sel.weapon) this.player.setWeapon(this.sel.weapon);
    this.hud.buildMenu(); this.hud.lights(-1);
    this.audio.idle(); this.audio.setMusic(0.5);
    this.camSnap = true; this.fade = 0;
  }

  selectTrack(i) {
    if (i === this.sel.track || this.phase !== 'menu' || this.mp) return;
    if (i > this.save.cleared) { this.audio.deny(); return; }        // locked until the level before it is cleared
    this.sel.track = i; this.save.track = i; this.store();
    this.load(i, () => this.toMenu());
  }

  selectBike(i) {
    this.sel.bike = i;
    if (this.save.bikes[i]) { this.save.bike = i; this.store(); }
    this.applyBike(); this.hud.buildMenu();
  }

  selectWeapon(id) {
    this.sel.weapon = id;
    const owned = !id || this.save.weapons[id];
    if (owned) { this.save.weapon = id; this.store(); }
    this.player.setWeapon(id);                 // show it in the rider's hand in the garage
    this.hud.buildMenu();
  }

  // What the big button does right now: buy the selected bike or weapon, or race.
  offer() {
    const s = this.save, pk = this.perks, i = this.sel.bike, b = BIKES[i], w = this.sel.weapon;
    if (!s.bikes[i]) return { kind: 'bike', name: b.name, price: b.price, locked: b.perk && !pk.bikes[b.id] ? PERKS.findIndex((p) => p.bike === b.id) + 1 : 0 };
    if (w && !s.weapons[w]) return { kind: 'weapon', name: WEAPONS[w].name, price: WEAPONS[w].price, locked: pk.weapons[w] ? 0 : WEAPONS[w].unlock };
    return null;
  }

  pressStart() {
    if (this.phase !== 'menu') return;
    const o = this.offer(), s = this.save;
    if (o) {
      if (o.locked || s.cash < o.price) { this.audio.deny(); return; }
      s.cash -= o.price;
      if (o.kind === 'bike') { s.bikes[this.sel.bike] = true; s.bike = this.sel.bike; } else { s.weapons[this.sel.weapon] = true; s.weapon = this.sel.weapon; }
      this.store(); this.audio.cash(); this.hud.buildMenu(); return;
    }
    if (this.mp) return;
    this.startRace();
  }

  cycleQuality() {
    if (this.phase !== 'menu') return;
    this.qName = Q_ORDER[(Q_ORDER.indexOf(this.qName) + 1) % Q_ORDER.length];
    this.save.quality = this.qName; this.store();
    this._applyQuality();
    this.load(this.sel.track, () => this.toMenu());
  }
  toggleSound() { this.audio.setMuted(!this.audio.muted); this.save.muted = this.audio.muted; this.store(); this.hud.refreshOpts(); }
  toggleAutoGas() { this.input.autoGas = !this.input.autoGas; this.save.autoGas = this.input.autoGas; this.store(); this.hud.refreshOpts(); }
  toggleMusic() { this.audio.musicOn = !this.audio.musicOn; this.audio.setMusic(0.5); this.save.music = this.audio.musicOn; this.store(); this.hud.refreshOpts(); }
  store() { try { localStorage.setItem(SAVE_KEY, JSON.stringify(this.save)); } catch (_) { /* storage unavailable */ } }

  // ------------------------------------------------------------- race
  startRace() {
    this.audio.init();
    this.gridReset();
    this.phase = 'countdown'; this.cd = 4.0; this.cdShown = -1; this.paused = false;
    this.hud.show('menu', false); this.hud.show('results', false); this.hud.show('hud', true); this.hud.show('touch', this.input.isTouch);
    this.hud.raceStart(this.rivals.length + 1, this.rivals.length + this.cops.length);
    this.audio.setMusic(0.2);
    this.input.take();
  }
  retry() { if (this.mp) return; this.hud.show('results', false); this.startRace(); }
  nextRoute() {
    if (this.mp || this.sel.track >= TRACKS.length - 1 || this.sel.track + 1 > this.save.cleared) return this.toMenu();
    this.hud.show('results', false); this.hud.show('hud', false);
    this.sel.track++; this.save.track = this.sel.track; this.store();
    this.load(this.sel.track, () => this.startRace());
  }
  togglePause() {
    if (this.phase !== 'race' && this.phase !== 'countdown') return;
    if (this.mp) {                     // a shared race cannot stop: the sheet only offers a way out
      const open = this.hud.el.pause.classList.contains('hide');
      this.hud.el.pauseSub.textContent = 'The race carries on for everyone else.';
      this.hud.pauseMode(true); this.hud.show('pause', open); return;
    }
    this.hud.pauseMode(false);
    this.paused = !this.paused;
    this.hud.el.pauseSub.textContent = this.def.name + ' — ' + (this.player.s / 1000).toFixed(1) + ' km in';
    this.hud.show('pause', this.paused);
    if (this.paused) this.audio.idle();
  }
  toggleCam() { this.camMode = (this.camMode + 1) % 2; }

  // Running order: finishers by time, then everyone still riding by distance, then riders who are out.
  standings() {
    const key = (b) => (b.finished ? 0 : (b.dead || b.out) ? 2 : 1);
    return [this.player, ...this.rivals].sort((a, b) => key(a) - key(b) || (a.finished ? a.finishT - b.finishT : b.s - a.s));
  }
  rank() { return this.standings().indexOf(this.player) + 1; }
  near(b) { return Math.abs(b.s - this.player.s) < 130; }
  shake(a) { this.shakeAmt = Math.max(this.shakeAmt, a); }
  bonus(n, text, kind = 'good') { this.raceCash += n; this.bonusCash = (this.bonusCash || 0) + n; this.hud.message(`${text} +$${n}`, kind); this.audio.cash(); }

  playerAttack(type) {
    const p = this.player; if (p.state !== 'ride' || p.finished) return;
    let side = 0, bd = 1e9;
    for (const o of this.bikers) {
      if (o === p || o.out || o.state !== 'ride') continue;
      const ds = Math.abs(o.s - p.s), dx = o.x - p.x;
      if (ds < 3 && Math.abs(dx) < 3.2 && ds + Math.abs(dx) < bd) { bd = ds + Math.abs(dx); side = dx >= 0 ? 1 : -1; }
    }
    if (!side) side = this.input.steer < -0.2 ? -1 : 1;
    p.attack(type, side);
  }

  // One rider lands a blow on another. A bare-handed punch on an armed rider can take the weapon.
  strike(by, victim, h) {
    let snatch = null;
    if (!h.kick && !h.weapon && !by.weapon && victim.weapon && Math.random() < (by.isPlayer ? 0.42 : 0.14)) snatch = victim.weapon;
    if (victim.remote) {                       // their own phone decides what the blow does to them
      if (this.net) this.net.sendHit(by.id, victim.id, h, snatch);
      this.onHit(by, victim, h.dmg, h);
    } else victim.takeHit(h, by);
    if (snatch) this.snatched(by, victim, snatch);
  }
  snatched(by, victim, w) {
    if (victim.weapon === w) victim.setWeapon(null);
    by.setWeapon(w);
    const name = (WEAPONS[w] ? WEAPONS[w].name : w).toUpperCase();
    if (by.isPlayer) this.hud.message('GRABBED THE ' + name, 'info');
    else if (victim.isPlayer) this.hud.message(by.name.toUpperCase() + ' TOOK YOUR ' + name, 'bad');
  }
  // A blow from another phone aimed at a rider this phone owns.
  mpHit(fromId, toId, h, snatch) {
    const by = this.byId && this.byId[fromId], v = this.byId && this.byId[toId];
    if (!by || !v || v.remote || v.state !== 'ride' || v.inv > 0 || v.out) return;
    v.takeHit(h, by);
    if (snatch && v.weapon === snatch) { v.setWeapon(null); if (v.isPlayer) this.hud.message(by.name.toUpperCase() + ' TOOK YOUR ' + (WEAPONS[snatch] ? WEAPONS[snatch].name : snatch).toUpperCase(), 'bad'); }
  }
  mpCredit(victimId, dead) {
    const v = this.byId && this.byId[victimId]; if (!v || this.phase !== 'race') return;
    this.stats.takedowns++; this.bonus(dead ? 500 : 150, v.name.toUpperCase() + (dead ? ' IS OUT!' : ' DOWN!'));
  }

  // event hooks called by Biker
  onSwing(b) { if (this.near(b)) this.audio.whoosh(); }
  onHit(by, victim, dmg, h) {
    victim.lastHitBy = by; victim.lastHitT = this.time;
    const a = by.model.root.position, c = victim.model.root.position, blade = h.weapon === 'machete' || h.weapon === 'katana';
    this.fx.flash((a.x + c.x) / 2, (a.y + c.y) / 2 + 1.15, (a.z + c.z) / 2, h.weapon ? 2.2 : 1.2);
    this.fx.sparks((a.x + c.x) / 2, (a.y + c.y) / 2 + 1.15, (a.z + c.z) / 2, 0, 1, 0, h.weapon ? 12 : 3, blade ? 8 : 5);
    if (this.near(victim)) { if (blade) this.audio.slash(); else this.audio.punch(dmg > 12); }
    if (victim.isPlayer) { this.hitFx = Math.min(1.6, 0.35 + dmg / 40); this.shake(0.3 + dmg / 60); }
    if (by.isPlayer) { if (!this.mp) this.hitStop = h.weapon ? 0.07 : 0.04; this.shake(h.weapon ? 0.35 : 0.18); }
  }
  onCrash(b, cause, by) {
    const p = b.model.root.position, dead = cause === 'dead';
    if (this.near(b)) { this.audio.crash(); this.fx.sparks(p.x, p.y + 0.5, p.z, 0, 3, 0, 26, 9); this.fx.debris(p.x, p.y, p.z, 0, 0); }
    if (b.remote) return;                       // the phone that owns this rider hands out the credit
    const who = by || (b.lastHitBy && this.time - b.lastHitT < 3 ? b.lastHitBy : null);
    if (who && who.remote && who.human && this.net) this.net.sendCredit(who.id, b.id, dead);
    if (b.isPlayer) {
      if (!this.mp) this.slowmo = 0.7;
      this.shake(1.3); this.stats.crashes++;
      b.dmg = Math.min(100, b.dmg + (cause === 'ko' || dead ? 6 : cause === 'car' ? 20 : 13));
      if (dead) { this.killer = who; this.endRace('wasted'); }
      else if (cause !== 'wreck') this.hud.message(cause === 'ko' ? 'KNOCKED OFF!' : 'WIPEOUT!', 'bad');
      return;
    }
    if (who && who.isPlayer && this.phase === 'race') {
      if (b.isCop) { this.stats.cops++; this.bonus(400, 'COP DOWN!'); }
      else { this.stats.takedowns++; this.bonus(dead ? 500 : 150, b.name.toUpperCase() + (dead ? ' IS OUT!' : ' DOWN!')); }
    }
  }
  onLand(b, impact, airT) {
    if (!b.isPlayer) return;
    this.shake(clamp(impact * 0.05, 0.1, 0.9));
    if (airT > 0.2) { this.audio.thud(); const p = b.model.root.position; for (let i = 0; i < 5; i++) this.fx.dustPuff(p.x, p.y, p.z, 0, 0, 0.6); }
    if (airT > 0.55 && this.phase === 'race') { const n = Math.round(airT * 10) * 10; this.airBonus += n; this.bonus(n, 'AIR TIME'); }
  }
  onScrape(b, side, dt) {
    const p = b.model.root.position;
    if (this.near(b) && Math.random() < 0.6) { this.track.sample(b.s, TT); this.fx.sparks(p.x + TT.rx * side * 0.4, p.y + 0.6, p.z + TT.rz * side * 0.4, TT.tx * b.v * 0.5, 1, TT.tz * b.v * 0.5, 3, 4); }
    if (b.isPlayer) { b.dmg = Math.min(100, b.dmg + dt * 5); this.shake(0.3); }
  }
  onSlide(b, dt) {
    if (!this.near(b) || Math.random() > 0.7) return;
    const p = b.model.root.position; this.track.sample(b.s, TT);
    this.fx.sparks(p.x, p.y + 0.15, p.z, TT.tx * b.v * 0.6, 1.5, TT.tz * b.v * 0.6, 2, 3);
  }
  onBodyHit(b) { if (this.near(b)) { this.audio.thud(); const p = b.model.rider.position; this.fx.dustPuff(p.x, p.y - 0.4, p.z, 0, 0, 0.5); } }
  onRemount() { /* nothing extra */ }
  onFinish(b) {
    if (b.isCop) return;
    this.finishOrder.push(b); b.finishPos = this.finishOrder.length; if (!b.remote) b.finishT = this.raceClock;
    if (b.isPlayer) this.endRace('finish');
  }

  endRace(kind) {
    if (this.phase !== 'race') return;
    this.phase = 'ending'; this.endKind = kind; this.endT = kind === 'finish' ? 3.0 : 2.4;
    const pos = this.rank();
    if (kind === 'finish') { this.hud.message(pos === 1 ? 'WINNER!' : `${pos}${ordinal(pos).toUpperCase()} PLACE`, 'good'); this.audio.fanfare(pos <= 3); }
    else if (kind === 'busted') { this.hud.message('BUSTED!', 'warn'); this.audio.fanfare(false); }
    else if (kind === 'wasted') { this.hud.message('WASTED', 'bad'); this.audio.fanfare(false); this.endT = 3.2; }
    else { this.hud.message('BIKE WRECKED', 'bad'); this.audio.fanfare(false); }
    this.orbit = 0.5;
  }

  showResults() {
    this.phase = 'results';
    const kind = this.endKind, pos = this.rank(), def = this.def, st = this.stats, rows = [], mp = this.mp, pk = this.perks;
    let total = 0, title, sub, good = true, perk = null;
    if (kind === 'finish') {
      const prize = Math.round(PRIZES[pos - 1] * def.prize * (1 + pk.prize) / 10) * 10; total += prize;
      title = pos === 1 ? 'WINNER' : `${pos}${ordinal(pos).toUpperCase()} PLACE`; good = pos <= def.qualify;
      const t = this.raceT;
      sub = `${def.name} · ${Math.floor(t / 60)}:${(t % 60 < 10 ? '0' : '') + (t % 60).toFixed(1)}`;
      rows.push(['Finishing prize', '$' + money(prize)]);
      if (!mp) {
        const best = this.save.best[def.id]; if (!best || pos < best) this.save.best[def.id] = pos;
        const idx = def.level - 1;
        if (pos <= def.qualify && idx === this.save.cleared) {
          // first time through: the next level opens and its perk is yours
          this.save.cleared++; this.perks = perksFor(this.save.cleared);
          const k = PERKS[idx], bonus = 500 * def.level + (k.cash || 0); total += bonus;
          rows.push([`Level ${def.level} cleared`, '$' + money(bonus)]);
          perk = k.text + (this.save.cleared < TRACKS.length ? ` · Level ${def.level + 1} unlocked` : '');
        } else if (pos > def.qualify) sub += ` · finish ${def.qualify === 1 ? '1st' : 'in the top ' + def.qualify} to clear`;
      }
    } else if (kind === 'busted') { title = 'BUSTED'; sub = 'The officer would like a word.'; good = false; rows.push(['Fine', '−$500']); total -= 500; }
    else if (kind === 'wasted') {
      const k = this.killer, w = this.player.lastWeaponHit;
      title = 'WASTED'; good = false; rows.push(['Hospital bill', '−$800']); total -= 800;
      sub = k ? `${k.name} and that ${w && WEAPONS[w] ? WEAPONS[w].name.toLowerCase() : 'blade'} ended your race.` : 'Your race ends on the tarmac.';
    } else { title = 'WRECKED'; sub = 'That bike is not going anywhere.'; good = false; rows.push(['Repairs', '−$400']); total -= 400; }
    const extra = this.bonusCash || 0; this.bonusCash = 0;
    const tdN = st.takedowns + st.cops, air = this.airBonus, tdCash = extra - air;
    if (tdN && tdCash > 0) { rows.push([`Takedowns × ${tdN}`, '$' + money(tdCash)]); total += tdCash; }
    if (st.near) { rows.push([`Near misses × ${st.near}`, '$' + money(st.near * 40)]); total += st.near * 40; }
    if (air) { rows.push(['Air time', '$' + money(air)]); total += air; }
    this.save.cash = Math.max(0, this.save.cash + total); this.store();
    rows.push(['Race total', (total < 0 ? '−$' : '$') + money(Math.abs(total)), true]);
    rows.push(['Wallet', '$' + money(this.save.cash)]);
    const sec = this.splits.length ? this.splits.map((t, i) => `S${i + 1} ${t.toFixed(2)}`).join('  ·  ') : '';
    this.hud.show('touch', false); this.hud.show('pause', false);
    const next = !mp && kind === 'finish' && this.sel.track < TRACKS.length - 1 && this.sel.track + 1 <= this.save.cleared;
    this.hud.results({ title, sub, rows, good, cls: this.classification(), sec, next, perk, mp: mp ? { host: mp.host } : null });
    this.audio.idle(); this.audio.setMusic(0.45);
  }

  // Race classification for the results sheet: finishers by time, then everyone still on the road by distance.
  classification() {
    const fmt = (t) => `${Math.floor(t / 60)}:${(t % 60 < 10 ? '0' : '') + (t % 60).toFixed(2)}`;
    const order = this.standings(), lead = order[0].finished ? order[0].finishT : 0;
    const cls = order.map((b, i) => ({ pos: i + 1, name: b.name.toUpperCase(), me: b.isPlayer, human: b.human,
      time: b.finished ? (i === 0 ? fmt(b.finishT) : '+' + (b.finishT - lead).toFixed(2)) : b.dead || b.out ? 'OUT' : b.isPlayer && this.endKind !== 'finish' ? 'DNF' : '—' }));
    return cls.filter((c) => c.pos <= 5 || c.me || (this.mp && c.human));
  }

  // Three timed sectors per route, compared against the best you have set.
  sectors() {
    const p = this.player, fin = this.track.finish, k = this.sector;
    if (k > 2 || p.s < fin * (k + 1) / 3) return;
    const t = this.raceT - this.sectorT0; this.sectorT0 = this.raceT; this.sector++; this.splits.push(t);
    const all = this.save.sectors || (this.save.sectors = {}), best = all[this.def.id] || (all[this.def.id] = []);
    const prev = best[k];
    if (!prev || t < prev) best[k] = +t.toFixed(3);
    if (k < 2) {
      const d = prev ? t - prev : 0;
      this.hud.message(`S${k + 1}  ${t.toFixed(2)}` + (prev ? `  ${d < 0 ? '−' : '+'}${Math.abs(d).toFixed(2)}` : ''), !prev || d < 0 ? 'good' : 'info');
    }
  }

  // Who is directly ahead and behind, and by how many seconds.
  intervals() {
    const p = this.player, list = this.standings();
    const i = list.indexOf(p), v = Math.max(p.v, 28);
    const row = (b, pos) => (b ? { pos, name: b.name.toUpperCase(), gap: b.finished || p.finished || b.dead || b.out ? null : (b.s - p.s) / v } : null);
    return { ahead: row(list[i - 1], i), me: i + 1, behind: row(list[i + 1], i + 2) };
  }

  collide(dt) {
    const p = this.player, bs = this.bikers;
    for (const b of bs) {
      if (b.out || b.state !== 'ride' || b.remote) continue;
      for (const c of this.traffic.near(b)) {
        if (!c.active) continue;
        const rel = b.v - c.v, ds = c.s - b.s;
        if (Math.abs(ds) > c.halfL + 1.0 + Math.abs(rel) * dt) continue;
        const dx = b.x - c.x, ov = c.halfW + 0.36 - Math.abs(dx);
        if (ov <= 0) {
          if (b.isPlayer && !c.missed && Math.abs(dx) < c.halfW + 1.35 && Math.abs(rel) > 20 && this.phase === 'race') {
            c.missed = true; this.stats.near++; this.raceCash += 40; this.audio.passBy(); this.hud.message('NEAR MISS +$40', 'info'); this.shake(0.25);
          }
          continue;
        }
        if (c.dir < 0 || Math.abs(rel) > 13) {
          b.crash('car', (dx >= 0 ? 1 : -1) * 3.5);
          if (b.isPlayer) this.audio.horn();
        } else if (Math.abs(dx) < c.halfW * 0.75 && ds > 0) {
          const hard = b.v - c.v > 3;
          b.v = Math.max(0, c.v - 3); b.s = Math.min(b.s, c.s - c.halfL - 1.25);
          if (b.isPlayer && hard) { b.dmg = Math.min(100, b.dmg + 5); this.shake(0.6); this.audio.thud(); }
        } else {
          b.x += Math.sign(dx || 1) * ov; b.pushVx += Math.sign(dx || 1) * 1.6; b.v *= 0.985; b.scrape = 1;
          if (this.near(b) && c.model) { const cp = c.model.root.position; this.fx.sparks((cp.x + b.model.root.position.x) / 2, cp.y + 0.7, (cp.z + b.model.root.position.z) / 2, 0, 1, 0, 3, 5); }
          if (b.isPlayer) { b.dmg = Math.min(100, b.dmg + 2); this.shake(0.3); }
        }
      }
    }
    for (let i = 0; i < bs.length; i++) {
      const a = bs[i]; if (a.out || a.state !== 'ride') continue;
      for (let j = i + 1; j < bs.length; j++) {
        const b = bs[j]; if (b.out || b.state !== 'ride') continue;
        const ds = b.s - a.s, dx = b.x - a.x;
        if (Math.abs(ds) > 1.9 || Math.abs(dx) > 0.78) continue;
        if (Math.abs(ds) > 1.2) {
          const rear = ds > 0 ? a : b, front = ds > 0 ? b : a;
          if (rear.remote) continue;
          if (rear.v > front.v) rear.v = Math.max(0, front.v - 0.5);
          rear.pushVx += (rear.x >= front.x ? 1 : -1) * 0.8;
        } else {
          // each phone only moves the riders it owns; the other side does the same from its end
          const sg = dx >= 0 ? 1 : -1, ov = 0.78 - Math.abs(dx), ka = b.remote ? 1 : 0.5, kb = a.remote ? 1 : 0.5;
          if (!a.remote) { a.x -= sg * ov * ka; a.pushVx -= sg * 0.6; }
          if (!b.remote) { b.x += sg * ov * kb; b.pushVx += sg * 0.6; }
        }
      }
    }
  }

  police(dt) {
    if (!this.cops.length) { this.copDist = -1; return; }
    const p = this.player, fr = p.s / this.track.finish, th = [0.2, 0.48, 0.74];
    if (this.phase === 'race' && this.copIdx < this.cops.length && fr > th[this.copIdx]) {
      const c = this.cops[this.copIdx++];
      c.vmax = p.vmax * 1.05; c.reset(Math.max(20, p.s - 120), 2.2); c.v = Math.max(22, p.v); c.setWeapon('baton');
      this.hud.message('POLICE ON YOUR TAIL', 'warn');
    }
    let nearest = -1, bust = false;
    const ps = p.state === 'ride' ? p.s : p.rs;
    for (const c of this.cops) {
      if (c.out) continue;
      if (p.s - c.s > 460 || c.s - p.s > 650) { c.out = true; c.model.root.visible = false; if (this.phase === 'race') this.hud.message('LOST THE POLICE', 'good'); continue; }
      if (c.state !== 'ride') continue;
      const d = Math.abs(c.s - ps); nearest = nearest < 0 ? d : Math.min(nearest, d);
      if (d < 16 && (p.state !== 'ride' || p.v < 3)) bust = true;
    }
    this.copDist = nearest;
    if (bust && this.phase === 'race' && this.raceT > 4) { this.bustT += dt; if (this.bustT > 0.7) this.endRace('busted'); } else this.bustT = 0;
  }

  emit(dt) {
    const p = this.player, fx = this.fx, def = this.def, tr = this.track;
    for (const b of this.bikers) {
      if (b.out || b.state !== 'ride' || b.v < 6 || Math.abs(b.s - p.s) > 170) continue;
      tr.sample(b.s, TT);
      const pos = b.model.root.position, rx = pos.x - TT.tx * 0.8, rz = pos.z - TT.tz * 0.8, n = b.v * dt;
      if (Math.abs(b.x) > RH + 0.3 && !def.city) { if (Math.random() < n * 0.5) fx.dustPuff(rx, pos.y, rz, TT.tx * b.v, TT.tz * b.v); }
      else if (def.wet && Math.random() < n * 0.42) fx.spray(rx, pos.y, rz, TT.tx * b.v, TT.tz * b.v);
      if (b.isPlayer && ((b.braking && b.v > 22) || b.sliding) && Math.random() < 0.4) fx.smoke(rx, pos.y, rz, TT.tx * b.v, TT.tz * b.v, 0.8, 0.2);
      if (b.nitroOn) fx.flame(pos.x + TT.rx * 0.2 - TT.tx * 1.1, pos.y + 0.62, pos.z + TT.rz * 0.2 - TT.tz * 1.1, TT.tx * (b.v - 9), 0.3, TT.tz * (b.v - 9));
    }
    if (def.wet) for (const c of this.traffic.cars) {
      if (!c.active || Math.abs(c.s - p.s) > 200 || Math.random() > Math.abs(c.v) * dt * 0.5) continue;
      tr.sample(c.s, TT); const pos = c.model.root.position, s = Math.random() < 0.5 ? 0.8 : -0.8;
      fx.spray(pos.x - TT.tx * c.dir * c.halfL + TT.rx * s, pos.y, pos.z - TT.tz * c.dir * c.halfL + TT.rz * s, TT.tx * c.v, TT.tz * c.v);
    }
  }

  sim(dt) {
    const p = this.player, hud = this.hud;
    const acts = this.input.take();
    for (const a of acts) {
      if (a === 'start') { if (this.phase === 'menu') { this.audio.init(); this.pressStart(); } }
      else if (a === 'pause') this.togglePause(); else if (a === 'cam') this.toggleCam();
      else if (this.phase === 'race' && !this.paused) this.playerAttack(a);
    }
    if (this.paused) return;
    const mp = this.mp, now = this.clock();
    if (this.phase === 'countdown') {
      // five red lights come on one by one, then all go out
      if (mp) this.cd = 4.0 - (now - mp.t0); else this.cd -= dt;
      const n = clamp(Math.floor((4.2 - this.cd) / 0.6), 0, 5);
      if (n !== this.cdShown) { this.cdShown = n; this.world.setStartLights(n); hud.lights(n); if (n > 0) this.audio.beep(false); }
      if (this.cd <= 0) { this.world.setStartLights(0); hud.lights(-1); hud.countdown('GO!'); this.audio.beep(true); this.phase = 'race'; }
    }
    if (this.phase === 'race' || this.phase === 'ending' || (mp && mp.live && this.phase === 'results')) {
      // in multiplayer every phone reads race time off the shared clock
      if (mp) this.raceClock = Math.max(0, now - mp.t0 - 4.0); else this.raceClock += dt;
      if (this.phase === 'race') { if (mp) this.raceT = this.raceClock; else this.raceT += dt; this.sectors(); }
      for (const b of this.bikers) b.update(dt, this.phase === 'race' ? this.input : null, now);
      this.collide(dt); this.police(dt); this.emit(dt);
      if (this.phase === 'race' && p.dmg >= 100) { if (p.state === 'ride') p.crash('wreck', 0); this.endRace('wrecked'); }
    }
    if (this.phase !== 'boot') this.traffic.update(dt, this.time, mp && mp.live ? Math.max(0, now - mp.t0) : undefined);
    // hide anyone who would otherwise clip through the camera
    const cp = this.camera.position;
    for (const b of this.bikers) {
      const clip = b !== p && this.phase !== 'menu' && b.model.root.position.distanceToSquared(cp) < 12;
      b.sync(dt, this.time, !b.out && !clip && Math.abs(b.s - p.s) < this.q.view);
    }
  }

  // ----------------------------------------------------------- camera
  updateCamera(dt) {
    const p = this.player, tr = this.track, cam = this.camera, P = p.model.root.position;
    const sf = clamp(p.v / 80, 0, 1);
    let k = 30, roll = 0, fovT = 60;
    if (this.phase === 'menu' || this.phase === 'ending' || this.phase === 'results') {
      this.orbit += dt * (this.phase === 'menu' ? 0.16 : 0.3);
      const rad = this.phase === 'menu' ? 5.4 : 6.6, a = this.orbit;
      _tl.set(P.x, P.y + 0.85, P.z);
      const tgt = p.state === 'ride' || this.phase === 'menu' ? _tl : _tl.copy(p.model.rider.position);
      _tp.set(tgt.x + Math.sin(a) * rad, tgt.y + 0.75 + Math.sin(a * 0.7) * 0.35, tgt.z + Math.cos(a) * rad);
      k = this.phase === 'menu' ? 8 : 3; fovT = 50;
    } else if (p.state !== 'ride') {
      const R = p.model.rider.position;
      tr.sample(p.rs - 7.5, A);
      _tp.set(A.x + A.rx * (p.rx + 2.2), Math.max(R.y + 1.8, A.y + 2), A.z + A.rz * (p.rx + 2.2));
      _tl.set(R.x, R.y + 0.2, R.z); k = 4.5; fovT = 55;
    } else if (this.camMode === 1) {
      tr.sample(p.s, A);
      const eye = lerp(1.52, 1.38, p.tuckW || 0), up = eye * Math.cos(p.lean), side = Math.sin(p.lean) * eye;
      _tp.set(P.x + A.rx * side + A.tx * 0.2, P.y + up, P.z + A.rz * side + A.tz * 0.2);
      tr.sample(p.s + 30, B);
      _tl.set(B.x + B.rx * p.x, B.y + 0.9, B.z + B.rz * p.x);
      roll = -p.lean * 0.55; k = 60; fovT = 72 + sf * 12 + (p.nitroOn ? 8 : 0);
    } else {
      const back = lerp(3.9, 4.7, sf), up = lerp(1.95, 1.75, sf);
      this.camX = damp(this.camX, p.x, 6, dt);
      tr.sample(p.s - back, A);
      _tp.set(A.x + A.rx * this.camX * 0.94, A.y + up + p.air * 0.6, A.z + A.rz * this.camX * 0.94);
      tr.sample(p.s + 13, B);
      _tl.set(B.x + B.rx * p.x * 0.88, B.y + 1.05 + p.air * 0.3, B.z + B.rz * p.x * 0.88);
      roll = -p.lean * 0.2; fovT = 58 + sf * 14 + (p.nitroOn ? 9 : 0);
      if (this.phase === 'countdown') k = 3;
    }
    p.model.body.visible = !(this.camMode === 1 && p.state === 'ride' && (this.phase === 'race' || this.phase === 'countdown'));
    if (this.camSnap) { this.camPos.copy(_tp); this.camLook.copy(_tl); this.camSnap = false; }
    else { this.camPos.lerp(_tp, 1 - Math.exp(-k * dt)); this.camLook.lerp(_tl, 1 - Math.exp(-k * 1.3 * dt)); }
    cam.position.copy(this.camPos);
    // rumble and impact shake
    this.shakeAmt = damp(this.shakeAmt, 0, 5, dt);
    const off = p.state === 'ride' && Math.abs(p.x) > RH + 0.3 && p.v > 8 ? 0.3 : 0;
    const sh = this.shakeAmt + off + (this.phase === 'race' ? sf * sf * 0.1 : 0);
    if (sh > 0.002) { cam.position.x += (Math.random() - 0.5) * sh * 0.22; cam.position.y += (Math.random() - 0.5) * sh * 0.22; cam.position.z += (Math.random() - 0.5) * sh * 0.22; }
    cam.up.set(0, 1, 0); cam.lookAt(this.camLook); cam.rotateZ(roll + (Math.random() - 0.5) * sh * 0.012);
    this.fov = damp(this.fov, fovT, 4, dt);
    const asp = cam.aspect;
    const f = asp >= 1.25 ? this.fov : clamp(2 * Math.atan(Math.tan((this.fov + 2) * Math.PI / 360) / Math.max(asp, 0.4) * 0.72) * 180 / Math.PI, this.fov, 104);
    if (Math.abs(f - cam.fov) > 0.01) { cam.fov = f; cam.updateProjectionMatrix(); }
    cam.updateMatrixWorld();
    this.fx.setScale(this.vh * this.renderer.getPixelRatio(), cam.fov);

    if (this.headlight) {
      tr.sample(p.s, A);
      this.headlight.position.set(P.x + A.tx * 0.9, P.y + 0.95, P.z + A.tz * 0.9);
      tr.sample(p.s + 42, B);
      this.headlight.target.position.set(B.x + B.rx * p.x, B.y - 0.4, B.z + B.rz * p.x);
      this.headlight.intensity = p.state === 'ride' ? 3200 : 500;
    }

    if (this.post.enabled) {
      const u = this.post.u, riding = this.phase === 'race' || this.phase === 'countdown';
      u.uTime.value = this.time;
      u.uBlur.value = riding && p.state === 'ride' ? clamp(sf * sf * 0.55 + (p.nitroOn ? 0.3 : 0), 0, 0.9) * 0.1 : 0;
      this.hitFx = damp(this.hitFx, 0, 3.5, dt); u.uHit.value = this.hitFx;
      u.uFade.value = this.fade;
      const sv = _v.copy(this.atmo.sunDir).multiplyScalar(1000).add(cam.position).project(cam);
      if (this.post.glare > 0 && sv.z < 1 && Math.abs(sv.x) < 1 && Math.abs(sv.y) < 1) u.uSun.value.set(sv.x * 0.5 + 0.5, sv.y * 0.5 + 0.5, clamp((1 - Math.max(Math.abs(sv.x), Math.abs(sv.y))) * 6, 0, 1));
      else u.uSun.value.z = 0;
      tr.sample(p.s + 90, B); _v.set(B.x, B.y + 1, B.z).project(cam);
      if (_v.z < 1) u.uCenter.value.set(clamp(_v.x * 0.5 + 0.5, 0.25, 0.75), clamp(_v.y * 0.5 + 0.5, 0.3, 0.7));
    }
  }

  hudState() {
    const p = this.player, fin = this.track.finish, dots = [];
    for (const r of this.rivals) dots.push({ p: clamp(r.s / fin, 0, 1) });
    for (const c of this.cops) dots.push(c.out ? null : { p: clamp(c.s / fin, 0, 1), cop: true });
    let target = null, bd = 9;
    for (const o of this.bikers) {
      if (o === p || o.out || o.state !== 'ride') continue;
      const d = Math.abs(o.s - p.s) + Math.abs(o.x - p.x);
      if (d < bd) { bd = d; target = { name: o.name + (o.weapon && WEAPONS[o.weapon] ? ' · ' + WEAPONS[o.weapon].name : ''), hp: o.health / o.maxHealth }; }
    }
    const tops = [0.2, 0.36, 0.53, 0.7, 0.86, 1.3], f = p.v / p.vmax;
    let gear = 0; while (gear < 5 && f > tops[gear]) gear++;
    const lo = gear ? tops[gear - 1] : 0, rpm = clamp(0.28 + 0.72 * (f - lo) / (tops[gear] - lo), 0, 1);
    this.rpm = rpm;
    return {
      pos: this.rank(), progress: clamp(p.s / fin, 0, 1), dots, dist: Math.min(p.s, fin), total: (fin / 1000).toFixed(1), time: this.raceT, cash: this.raceCash,
      hp: p.health / p.maxHealth, dmg: 1 - p.dmg / 100, weapon: p.weapon ? (WEAPONS[p.weapon] ? WEAPONS[p.weapon].name : p.weapon).toUpperCase() : 'FISTS', target, speed: p.v * 3.6, rpm, gear: gear + 1, nitro: p.nitro,
      cop: this.copDist >= 0 && this.copDist < 260, draft: p.draft > 0.3 && p.state === 'ride',
    };
  }

  // ------------------------------------------------------------- loop
  step(rdt) {
    let dt = rdt;
    if (this.slowmo > 0) { this.slowmo -= rdt; dt *= 0.32; }
    if (this.hitStop > 0) { this.hitStop -= rdt; dt *= 0.06; }
    if (this.paused) dt = 0;
    if (this.net) this.net.update();
    this.time += dt; this.timeU.value = this.time;
    this.input.update(rdt);
    this.sim(dt);
    if (this.phase === 'ending' && !this.paused) { this.endT -= rdt; if (this.endT <= 0) this.showResults(); }
    if (this.mp && this.phase === 'results') { this.towerT -= rdt; if (this.towerT <= 0) { this.towerT = 0.5; this.hud.resultsClass(this.classification()); } }
    this.fade = Math.min(1, this.fade + rdt * 1.6);
    this.updateCamera(rdt);
    const p = this.player;
    this.atmo.update(this.camera, dt, this.time, _f.set(p.model.root.position.x, p.model.root.position.y, p.model.root.position.z));
    this.weather(p.s);
    this.world.update(p.s, this.camera, dt, this.q.view);
    if (this.grass) { this.camera.getWorldDirection(_r); this.grass.update(this.camera, _r.x, _r.z); }
    this.fx.update(dt);
    if (this.phase === 'race' || this.phase === 'countdown' || this.phase === 'ending') {
      const h = this.hudState(); this.hud.update(h);
      this.towerT -= rdt; if (this.towerT <= 0) { this.towerT = 0.2; this.hud.tower(this.intervals()); }
      if (!this.paused && this.phase !== 'ending') {
        const sk = p.state === 'ride' && ((p.braking && p.v > 12) || p.sliding) ? 1 : (p.state === 'ride' && Math.abs(p.x) > RH + 0.3 ? clamp(p.v / 30, 0, 0.5) : 0);
        const ps = p.state === 'ride' ? p.s : p.rs;
        this.audio.drive(this.rpm, p.state === 'ride' ? (this.input.throttle > 0 ? 1 : 0.15) : 0, clamp(p.v / 80, 0, 1), sk, p.scrape, this.copDist, !!this.def.rain, rdt, this.world.inZone(ps) ? 1 : 0);
      } else this.audio._music(rdt);
    } else if (this.audio.ctx) this.audio._music(rdt);
  }

  // Fog banks and rain squalls drift along the route, so visibility keeps changing through a race.
  weather(s) {
    const d = this.def, dy = d.dyn; if (!dy) return;
    if (dy.fog) {
      const k = 0.5 + 0.5 * Math.sin(s / dy.period * 6.283 + d.seed), f = 1 - dy.fog * k * k;
      this.scene.fog.near = d.fog.near * f; this.scene.fog.far = d.fog.far * f;
    }
    if (d.rain && this.atmo.rainMat) {
      const k = 0.55 + 0.45 * Math.sin(s / dy.period * 4.4 + d.seed * 1.7);
      this.atmo.rainMat.uniforms.uColor.value.setRGB(0.55 * k, 0.62 * k, 0.78 * k);
      if (this.post.enabled) this.post.u.uLens.value = k;
      // the road's water film follows the squalls: sheeting in the downpour, drying between showers
      if (this.world.wetU) this.world.wetU.value = Math.min(1, 0.55 + 0.5 * k);
    }
  }

  // ------------------------------------------------------ multiplayer
  // Open a session over the given link ('bt' on Android, 'local' between browser tabs for testing).
  mpOpen(kind, role, address) {
    this.mpClose(true);
    const tr = makeTransport(kind);
    if (!tr) return null;
    this.net = new Session(this, tr, role, address);
    return this.net;
  }
  mpClose(quiet) {
    if (this.net) { this.net.close(); this.net = null; }
    const was = this.mp; this.mp = null;
    if (was && !quiet) { this.hud.lobbyHide(); this.load(this.sel.track, () => this.toMenu()); }
  }
  // Host's order to load a level with a given roster; every phone builds the same world from it.
  mpLoad(cfg, done) {
    this.mp = { roster: cfg.roster, myId: cfg.me, host: cfg.host, live: false, t0: 0, level: cfg.level };
    this.sel.track = cfg.level;
    this.hud.lobbyHide(); this.hud.show('menu', false); this.hud.show('results', false); this.hud.show('pause', false);
    this.load(cfg.level, () => { this.phase = 'menu'; this.gridReset(); this.hud.loading(true, 'WAITING FOR THE OTHER RIDERS'); done(); });
  }
  // Everyone is loaded: the lights start at t0 on the shared clock.
  mpGo(t0) {
    if (!this.mp) return;
    this.mp.t0 = t0; this.mp.live = true;
    this.hud.loading(false);
    this.startRace();
  }
  // The session is over (host left, link dropped).
  mpEnded(text) {
    this.net = null; const was = this.mp; this.mp = null;
    this.hud.lobbyHide(); this.hud.loading(false);
    if (was) this.load(Math.min(this.sel.track, this.save.cleared), () => { this.toMenu(); this.hud.notice(text); });
    else this.hud.notice(text);
  }

  loop(t) {
    requestAnimationFrame((x) => this.loop(x));
    const now = t / 1000, rdt = clamp(now - this.last, 0.001, 0.05); this.last = now;
    if (this.phase === 'boot' || !this.scene) { if (this.net) this.net.update(); return; }
    this.step(rdt);
    this.post.render(this.scene, this.camera);
    // adaptive resolution keeps the frame rate up on slower GPUs
    this.ftAvg = lerp(this.ftAvg, rdt, 0.05); this.dynT += rdt;
    if (this.dynT > 1.2 && this.phase === 'race' && !this.paused) {
      this.dynT = 0;
      // react below ~52 fps, go as low as half resolution, and only climb back when there is clear headroom
      if (this.ftAvg > 1 / 52 && this.dynScale > 0.5) { this.dynScale = Math.max(0.5, this.dynScale - (this.ftAvg > 1 / 35 ? 0.2 : 0.1)); this.resize(); this.dynHold = 6; }
      else if (this.ftAvg < 1 / 62 && this.dynScale < 1 && --this.dynHold <= 0) { this.dynScale = Math.min(1, this.dynScale + 0.05); this.resize(); }
    }
  }
}

window.__rr = new Game();
