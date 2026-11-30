// DOM overlay: race HUD, garage menu, results and pause sheets.
import { TRACKS, BIKES, WEAPONS, SHOP_WEAPONS, FIST, PERKS } from './config.js';
import { hasBluetooth } from './net.js';
import { Controls } from './controls.js';

const $ = (id) => document.getElementById(id);
const ORD = ['th', 'st', 'nd', 'rd'];
export const ordinal = (n) => (n % 100 > 10 && n % 100 < 14 ? 'th' : ORD[n % 10] || 'th');
const money = (n) => Math.round(n).toLocaleString('en-US');

export class Hud {
  constructor(game) {
    this.g = game; this.last = {};
    this.el = {};
    for (const id of ['hud', 'touch', 'menu', 'results', 'pause', 'loading', 'posN', 'posS', 'posT', 'progFill', 'progDots', 'progMe', 'distL', 'timeL', 'cashL',
      'hpFill', 'dmgFill', 'wpL', 'target', 'tName', 'tFill', 'rpmArc', 'spdN', 'gearL', 'nitroFill', 'cop', 'msg', 'count', 'wallet', 'trackList', 'bikeList',
      'lights', 'tower', 'draft', 'resClass', 'resSec', 'weaponList', 'nextPerk', 'resPerk', 'lobby', 'lobSub', 'lobName', 'lobList', 'lobClose', 'lobAlt', 'lobMain', 'notice', 'optMP',
      'pzRestart', 'pzResume', 'pzQuit', 'pzCtl', 'optC',
      'optQ', 'optS', 'optM', 'optA', 'optF', 'btnStart', 'help', 'resTitle', 'resSub', 'resRows', 'resRetry', 'resMenu', 'resNext', 'pauseSub', 'loadT']) this.el[id] = $(id);
    const inp = game.input, click = (id, fn) => $(id).addEventListener('click', (e) => { e.preventDefault(); game.audio.init(); game.audio.click(); fn(); });
    inp.bindButton($('tLeft'), 'left'); inp.bindButton($('tRight'), 'right'); inp.bindButton($('tBrake'), 'brake'); inp.bindButton($('tNitro'), 'nitro'); inp.bindButton($('tGas'), 'gas');
    inp.bindButton($('tPunch'), 'punch', true); inp.bindButton($('tKick'), 'kick', true);
    click('btnPause', () => game.togglePause()); click('btnCam', () => game.toggleCam());
    click('btnStart', () => game.pressStart());
    click('optQ', () => game.cycleQuality()); click('optS', () => game.toggleSound()); click('optM', () => game.toggleMusic());
    click('optA', () => game.toggleAutoGas());
    click('optMP', () => this.lobbyOpen());
    click('lobClose', () => { if (game.net) game.mpClose(); else this.lobbyHide(); });
    click('lobMain', () => this.lobbyAct('main')); click('lobAlt', () => this.lobbyAct('alt'));
    this.el.lobName.addEventListener('input', () => { game.save.name = this.el.lobName.value.toUpperCase().replace(/[^A-Z0-9 ]/g, '').slice(0, 10); game.store(); });
    for (const ev of ['keydown', 'keyup']) this.el.lobName.addEventListener(ev, (e) => e.stopPropagation());
    let localMp = false; try { localMp = new URLSearchParams(location.search).get('mp') === 'local'; } catch (_) { /* ignore */ }
    this.mpKind = hasBluetooth() ? 'bt' : localMp ? 'local' : null;
    click('optF', () => { try { const d = document; (d.fullscreenElement ? d.exitFullscreen() : $('app').requestFullscreen()).catch(() => {}); } catch (_) {} });
    click('resRetry', () => { if (game.mp) { if (game.net && game.net.host) game.net.start(); } else game.retry(); });
    click('resMenu', () => { if (game.mp) game.mpClose(); else game.toMenu(); }); click('resNext', () => game.nextRoute());
    click('pzResume', () => game.togglePause());
    click('pzRestart', () => { game.togglePause(); game.retry(); });
    click('pzQuit', () => { if (game.mp) { this.show('pause', false); game.mpClose(); } else { game.togglePause(); game.toMenu(); } });
    // the Android app is already full screen
    if (/RedlineRiotApp/.test(navigator.userAgent)) $('optF').classList.add('hide');
    this.ctl = new Controls(game);
    this.el.help.innerHTML = inp.isTouch
      ? 'Hold GAS to accelerate, steer with the arrows, BRAKE to slow. HIT swings your weapon (or your fist) at whoever is beside you; punch an armed rider bare-handed to snatch their weapon.'
      : '<kbd>&larr;</kbd><kbd>&rarr;</kbd> steer &nbsp; <kbd>&uarr;</kbd> gas &nbsp; <kbd>&darr;</kbd> brake &nbsp; <kbd>J</kbd> hit / weapon &nbsp; <kbd>K</kbd> kick &nbsp; <kbd>Shift</kbd> nitro &nbsp; <kbd>C</kbd> camera &nbsp; <kbd>P</kbd> pause &nbsp; <kbd>Enter</kbd> start';
  }

  show(id, on) { this.el[id].classList.toggle('hide', !on); }
  loading(on, text) { if (text) this.el.loadT.textContent = text; this.el.loading.classList.toggle('out', !on); }

  set(key, value, fn) { if (this.last[key] !== value) { this.last[key] = value; fn(value); } }

  refreshOpts() {
    const g = this.g, e = this.el;
    e.optQ.textContent = 'GRAPHICS: ' + g.qName.toUpperCase();
    e.optS.textContent = 'SOUND: ' + (g.audio.muted ? 'OFF' : 'ON');
    e.optM.textContent = 'MUSIC: ' + (g.audio.musicOn ? 'ON' : 'OFF');
    e.optA.textContent = 'AUTO-GAS: ' + (g.input.autoGas ? 'ON' : 'OFF');
    e.touch.classList.toggle('auto', g.input.autoGas);
  }
  pauseMode(mp) { this.el.pzRestart.classList.toggle('hide', mp); this.el.pzResume.textContent = mp ? 'KEEP RACING' : 'RESUME'; this.el.pzQuit.textContent = mp ? 'LEAVE RACE' : 'QUIT'; }

  // Short message over the garage (used when a multiplayer session ends).
  notice(text) {
    const n = this.el.notice; n.textContent = text; n.classList.remove('hide');
    clearTimeout(this.noticeT); this.noticeT = setTimeout(() => n.classList.add('hide'), 4500);
  }

  // ------------------------------------------------------ multiplayer
  lobbyHide() { this.show('lobby', false); }
  lobbyOpen() { this.el.lobName.value = this.g.save.name || ''; this.lobby(this.g.net); this.show('lobby', true); }
  lobbyAct(which) {
    const g = this.g, n = g.net;
    if (!n) { if (this.mpKind) g.mpOpen(this.mpKind, which === 'main' ? 'host' : 'client'); return; }
    if (n.host) { if (which === 'main') n.start(); return; }
    if (which === 'alt' && !n.linked) n.scan();
  }
  // Draw the lobby for the current session (or the host / join choice when there is none).
  lobby(n) {
    const e = this.el, g = this.g, btn = (el, text, on = true, off = false) => { el.textContent = text; el.classList.toggle('hide', !on); el.disabled = off; };
    e.lobName.classList.toggle('hide', !!n || !this.mpKind);
    if (!n) {
      e.lobList.innerHTML = '';
      if (!this.mpKind) {
        e.lobSub.textContent = 'Bluetooth racing for 2 to 4 riders runs in the Android app. Install the APK on each phone, then host on one and join from the others.';
        btn(e.lobMain, '', false); btn(e.lobAlt, '', false);
      } else {
        e.lobSub.textContent = 'Race 2 to 4 riders over Bluetooth. One phone hosts, the others join; the host picks the level in the garage first. AI fills the rest of the grid.';
        btn(e.lobMain, 'HOST A RACE'); btn(e.lobAlt, 'JOIN A RACE');
      }
      btn(e.lobClose, 'CLOSE'); return;
    }
    const lvl = TRACKS[n.level], who = (p) => `<div class="${p.id === n.myId ? 'me' : ''}"><span>${p.name}</span><i>${BIKES[p.bike] ? BIKES[p.bike].name : ''}${p.id === 0 ? ' · HOST' : ''}</i></div>`;
    if (n.host) {
      e.lobSub.textContent = `Level ${lvl.level} · ${lvl.name}. ${n.status || 'Waiting for riders to join'}. Other phones: MULTIPLAYER → JOIN A RACE.`;
      e.lobList.innerHTML = n.players.map(who).join('');
      btn(e.lobMain, n.players.length < 2 ? 'WAITING FOR RIDERS' : `START · ${n.players.length} RIDERS`, true, n.players.length < 2); btn(e.lobAlt, '', false);
    } else if (n.linked && n.players.length) {
      e.lobSub.textContent = `Level ${lvl.level} · ${lvl.name}. Waiting for the host to start.`;
      e.lobList.innerHTML = n.players.map(who).join('');
      btn(e.lobMain, '', false); btn(e.lobAlt, '', false);
    } else {
      e.lobSub.textContent = (n.status || 'Searching for a host nearby') + '. Tap the host phone when it appears.';
      e.lobList.innerHTML = '';
      for (const d of n.devices) {
        const b = document.createElement('button'); b.innerHTML = `<span></span><i>${d.paired ? 'PAIRED' : 'NEARBY'}</i>`; b.firstChild.textContent = d.name;
        b.addEventListener('click', () => { g.audio.click(); n.join(d.address); });
        e.lobList.appendChild(b);
      }
      btn(e.lobMain, '', false); btn(e.lobAlt, 'SEARCH AGAIN', !n.linked);
    }
    btn(e.lobClose, n.host ? 'CLOSE RACE' : 'LEAVE');
  }

  buildMenu() {
    const g = this.g, e = this.el, s = g.save, pk = g.perks;
    e.wallet.textContent = money(s.cash);
    e.trackList.innerHTML = ''; e.bikeList.innerHTML = ''; e.weaponList.innerHTML = '';
    const card = (list, cls, html, fn) => {
      const b = document.createElement('button'); b.className = 'card' + cls; b.innerHTML = html;
      b.addEventListener('click', () => { g.audio.init(); g.audio.click(); fn(); });
      list.appendChild(b); return b;
    };
    // bring the selected card of a row into view without scrolling the page itself
    const centre = (list, b) => { if (b) list.scrollLeft = b.offsetLeft - list.offsetLeft - (list.clientWidth - b.offsetWidth) / 2; };
    let selCard = null, selBike = null, selWp = null;
    TRACKS.forEach((t, i) => {
      const best = s.best[t.id], locked = i > s.cleared, done = i < s.cleared;
      const b = card(e.trackList, (i === g.sel.track ? ' sel' : '') + (locked ? ' lock' : '') + (done ? ' done' : ''),
        `<small>${t.level}</small><b>${t.name}</b><span>${t.tag}</span><span>${locked ? `Locked &middot; clear level ${t.level - 1}` : `${(t.length / 1000).toFixed(1)} km ${done ? '&middot; <em>Cleared</em>' : ''} ${best ? `&middot; <em>Best ${best}${ordinal(best)}</em>` : ''}`}</span>`,
        () => g.selectTrack(i));
      if (i === g.sel.track) selCard = b;
    });
    const cur = TRACKS[g.sel.track], perk = PERKS[g.sel.track];
    e.nextPerk.innerHTML = g.sel.track < s.cleared ? `Level ${cur.level} cleared.` + (s.cleared < TRACKS.length ? ` Next up: level ${s.cleared + 1}.` : ' You have cleared them all.')
      : `Finish ${cur.qualify === 1 ? '1st' : 'in the top ' + cur.qualify} to clear level ${cur.level} and earn: <b>${perk.text}</b>`;
    BIKES.forEach((k, i) => {
      const owned = s.bikes[i], locked = !owned && k.perk && !pk.bikes[k.id];
      const b = card(e.bikeList, (i === g.sel.bike ? ' sel' : '') + (locked ? ' lock' : ''),
        `<b>${k.name}</b><span>${owned ? 'Owned' : locked ? `Locked &middot; clear level ${PERKS.findIndex((p) => p.bike === k.id) + 1}` : `<em>$${money(k.price)}</em>`} &middot; ${Math.round(k.vmax * 3.6)} km/h</span>` +
        `<div class="stat">SPEED<i style="--v:${Math.round(k.vmax / 92 * 100)}%"></i></div><div class="stat">ACCEL<i style="--v:${Math.round(k.accel / 25 * 100)}%"></i></div>`,
        () => g.selectBike(i));
      if (i === g.sel.bike) selBike = b;
    });
    const wcard = (id, name, state, dmg, reach, sel, locked) => card(e.weaponList, (sel ? ' sel' : '') + (locked ? ' lock' : ''),
      `<b>${name}</b><span>${state}</span><div class="stat">HURT<i style="--v:${Math.round(dmg / 84 * 100)}%"></i></div><div class="stat">REACH<i style="--v:${Math.round(reach / 2.5 * 100)}%"></i></div>`,
      () => g.selectWeapon(id));
    selWp = wcard(null, 'Fists', 'Free &middot; snatch what you can', FIST.dmg, FIST.reach, !g.sel.weapon, false);
    for (const id of SHOP_WEAPONS) {
      const w = WEAPONS[id], owned = s.weapons[id], locked = !owned && !pk.weapons[id];
      const b = wcard(id, w.name, owned ? (s.weapon === id ? '<em>In hand</em>' : 'Owned') : locked ? `Locked &middot; clear level ${w.unlock}` : `<em>$${money(w.price)}</em>${w.lethal ? ' &middot; lethal' : ''}`, w.dmg, w.reach, g.sel.weapon === id, locked);
      if (g.sel.weapon === id) selWp = b;
    }
    centre(e.trackList, selCard); centre(e.bikeList, selBike); centre(e.weaponList, selWp);
    const o = g.offer();
    e.btnStart.disabled = !!o && (!!o.locked || s.cash < o.price);
    e.btnStart.textContent = !o ? 'START RACE' : o.locked ? `CLEAR LEVEL ${o.locked} FIRST` : s.cash >= o.price ? `BUY ${o.name.toUpperCase()} · $${money(o.price)}` : `NEED $${money(o.price)}`;
    this.refreshOpts();
  }

  message(text, kind = 'info') {
    const m = this.el.msg; m.textContent = text; m.className = kind; void m.offsetWidth; m.classList.add('go');
  }
  // Start-light strip: n lights lit, or -1 to hide it.
  lights(n) {
    const el = this.el.lights; el.classList.toggle('hide', n < 0);
    for (let i = 0; i < el.children.length; i++) el.children[i].classList.toggle('on', i < n);
  }

  // Broadcast-style interval panel: rider ahead, you, rider behind.
  tower(t) {
    const gap = (g) => (g === null ? '' : (g >= 0 ? '−' : '+') + Math.min(99.9, Math.abs(g)).toFixed(1));
    const row = (r, cls) => (r ? `<div class="${cls}"><b>${r.pos}</b><span>${r.name}</span><i>${gap(r.gap)}</i></div>` : '');
    const html = row(t.ahead, '') + `<div class="me"><b>${t.me}</b><span>YOU</span><i></i></div>` + row(t.behind, '');
    this.set('tower', html, (v) => { this.el.tower.innerHTML = v; });
  }

  countdown(text) { const c = this.el.count; c.textContent = text; c.className = ''; void c.offsetWidth; c.classList.add('go'); }

  raceStart(total, nDots) {
    this.last = {};
    this.el.posT.textContent = total;
    this.el.progDots.innerHTML = ''; this.dots = [];
    for (let i = 0; i < nDots; i++) { const d = document.createElement('i'); this.el.progDots.appendChild(d); this.dots.push(d); }
    this.el.msg.className = ''; this.el.count.className = '';
  }

  update(h) {
    const e = this.el;
    this.set('pos', h.pos, (v) => { e.posN.textContent = v; e.posS.textContent = ordinal(v); });
    this.set('prog', Math.round(h.progress * 500), (v) => { e.progFill.style.transform = `scaleX(${v / 500})`; e.progMe.style.left = v / 5 + '%'; });
    for (let i = 0; i < this.dots.length; i++) {
      const d = h.dots[i], el = this.dots[i];
      this.set('d' + i, d ? Math.round(d.p * 300) + (d.cop ? 1000 : 0) : -1, (v) => { if (v < 0) el.style.display = 'none'; else { el.style.display = ''; el.style.left = (v % 1000) / 3 + '%'; el.className = v >= 1000 ? 'cop' : ''; } });
    }
    this.set('dist', (h.dist / 1000).toFixed(1), (v) => { e.distL.textContent = v + ' / ' + h.total + ' KM'; });
    this.set('time', Math.floor(h.time * 10), (v) => { const t = v / 10; e.timeL.textContent = Math.floor(t / 60) + ':' + (t % 60 < 10 ? '0' : '') + (t % 60).toFixed(1); });
    this.set('cash', Math.round(h.cash), (v) => { e.cashL.textContent = money(v); });
    this.set('hp', Math.round(h.hp * 50), (v) => { e.hpFill.style.transform = `scaleX(${v / 50})`; });
    this.set('dmg', Math.round(h.dmg * 50), (v) => { e.dmgFill.style.transform = `scaleX(${v / 50})`; });
    this.set('wp', h.weapon, (v) => { e.wpL.textContent = v; $('tPunch').textContent = v === 'FISTS' ? 'PUNCH' : 'SWING'; });
    this.set('tg', h.target ? h.target.name : '', (v) => { e.target.classList.toggle('hide', !v); e.tName.textContent = v.toUpperCase(); });
    if (h.target) this.set('tgh', Math.round(h.target.hp * 50), (v) => { e.tFill.style.transform = `scaleX(${v / 50})`; });
    this.set('spd', Math.round(h.speed), (v) => { e.spdN.textContent = v; });
    this.set('rpm', Math.round(h.rpm * 50), (v) => { e.rpmArc.setAttribute('stroke-dasharray', `${v} 100`); e.rpmArc.setAttribute('stroke', v > 44 ? '#ff4a1f' : '#ffb020'); });
    this.set('gear', h.gear, (v) => { e.gearL.textContent = v; });
    this.set('nitro', Math.round(h.nitro * 60), (v) => { e.nitroFill.style.transform = `scaleX(${v / 60})`; });
    this.set('cop', h.cop, (v) => { e.cop.classList.toggle('hide', !v); });
    this.set('draft', h.draft, (v) => { e.draft.classList.toggle('hide', !v); });
  }

  results(r) {
    const e = this.el;
    e.resTitle.textContent = r.title; e.resTitle.style.color = r.good ? 'var(--acc2)' : 'var(--bad)';
    e.resSub.textContent = r.sub;
    e.resRows.innerHTML = r.rows.map(([k, v, tot]) => `<tr${tot ? ' class="tot"' : ''}><td>${k}</td><td>${v}</td></tr>`).join('');
    e.resClass.innerHTML = (r.cls || []).map((c) => `<tr${c.me ? ' class="me"' : ''}><td>${c.pos}</td><td>${c.name}</td><td>${c.time}</td></tr>`).join('');
    e.resSec.textContent = r.sec || '';
    e.resNext.classList.toggle('hide', !r.next);
    e.resNext.textContent = 'NEXT LEVEL';
    e.resPerk.classList.toggle('hide', !r.perk); e.resPerk.textContent = r.perk ? 'UNLOCKED: ' + r.perk : '';
    // in multiplayer only the host can run the race again; everyone can leave
    e.resRetry.classList.toggle('hide', !!r.mp && !r.mp.host); e.resRetry.textContent = r.mp ? 'RACE AGAIN' : 'RETRY';
    e.resMenu.textContent = r.mp ? 'LEAVE' : 'GARAGE';
    this.show('results', true);
  }
  resultsClass(cls) {
    const html = cls.map((c) => `<tr${c.me ? ' class="me"' : ''}><td>${c.pos}</td><td>${c.name}</td><td>${c.time}</td></tr>`).join('');
    this.set('rcls', html, (v) => { this.el.resClass.innerHTML = v; });
  }
}
export { money };
