// DOM overlay: race HUD, garage menu, results and pause sheets.
import { TRACKS, BIKES } from './config.js';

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
      'lights', 'tower', 'draft', 'resClass', 'resSec',
      'optQ', 'optS', 'optM', 'optA', 'optF', 'btnStart', 'help', 'resTitle', 'resSub', 'resRows', 'resRetry', 'resMenu', 'resNext', 'pauseSub', 'loadT']) this.el[id] = $(id);
    const inp = game.input, click = (id, fn) => $(id).addEventListener('click', (e) => { e.preventDefault(); game.audio.init(); game.audio.click(); fn(); });
    inp.bindButton($('tLeft'), 'left'); inp.bindButton($('tRight'), 'right'); inp.bindButton($('tBrake'), 'brake'); inp.bindButton($('tNitro'), 'nitro');
    inp.bindButton($('tPunch'), 'punch', true); inp.bindButton($('tKick'), 'kick', true);
    click('btnPause', () => game.togglePause()); click('btnCam', () => game.toggleCam());
    click('btnStart', () => game.pressStart());
    click('optQ', () => game.cycleQuality()); click('optS', () => game.toggleSound()); click('optM', () => game.toggleMusic());
    click('optA', () => { inp.autoGas = !inp.autoGas; this.refreshOpts(); });
    click('optF', () => { try { const d = document; (d.fullscreenElement ? d.exitFullscreen() : $('app').requestFullscreen()).catch(() => {}); } catch (_) {} });
    click('resRetry', () => game.retry()); click('resMenu', () => game.toMenu()); click('resNext', () => game.nextRoute());
    click('pzResume', () => game.togglePause()); click('pzRestart', () => { game.togglePause(); game.retry(); }); click('pzQuit', () => { game.togglePause(); game.toMenu(); });
    // the Android app is already full screen
    if (/RedlineRiotApp/.test(navigator.userAgent)) $('optF').classList.add('hide');
    this.el.help.innerHTML = inp.isTouch
      ? 'Throttle is automatic — steer with the arrows, hold BRAKE to slow. PUNCH and KICK hit whoever is beside you.'
      : '<kbd>&larr;</kbd><kbd>&rarr;</kbd> steer &nbsp; <kbd>&uarr;</kbd> gas &nbsp; <kbd>&darr;</kbd> brake &nbsp; <kbd>J</kbd> punch &nbsp; <kbd>K</kbd> kick &nbsp; <kbd>Shift</kbd> nitro &nbsp; <kbd>C</kbd> camera &nbsp; <kbd>P</kbd> pause &nbsp; <kbd>Enter</kbd> start';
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
  }

  buildMenu() {
    const g = this.g, e = this.el, s = g.save;
    e.wallet.textContent = money(s.cash);
    e.trackList.innerHTML = ''; e.bikeList.innerHTML = '';
    TRACKS.forEach((t, i) => {
      const b = document.createElement('button'); b.className = 'card' + (i === g.sel.track ? ' sel' : '');
      const best = s.best[t.id];
      b.innerHTML = `<b>${t.name}</b><span>${t.tag}</span><span>${(t.length / 1000).toFixed(1)} km &middot; Level ${t.level} ${best ? `&middot; <em>Best ${best}${ordinal(best)}</em>` : ''}</span>`;
      b.addEventListener('click', () => { g.audio.init(); g.audio.click(); g.selectTrack(i); });
      e.trackList.appendChild(b);
    });
    BIKES.forEach((k, i) => {
      const b = document.createElement('button'); b.className = 'card' + (i === g.sel.bike ? ' sel' : '');
      const owned = s.bikes[i];
      b.innerHTML = `<b>${k.name}</b><span>${owned ? 'Owned' : `<em>$${money(k.price)}</em>`} &middot; ${Math.round(k.vmax * 3.6)} km/h</span>` +
        `<div class="stat">SPEED<i style="--v:${Math.round(k.vmax / 80 * 100)}%"></i></div><div class="stat">ACCEL<i style="--v:${Math.round(k.accel / 20 * 100)}%"></i></div>`;
      b.addEventListener('click', () => { g.audio.init(); g.audio.click(); g.selectBike(i); });
      e.bikeList.appendChild(b);
    });
    const bike = BIKES[g.sel.bike], owned = s.bikes[g.sel.bike];
    e.btnStart.disabled = !owned && s.cash < bike.price;
    e.btnStart.textContent = owned ? 'START RACE' : (s.cash >= bike.price ? `BUY · $${money(bike.price)}` : `NEED $${money(bike.price)}`);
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
    this.set('wp', h.weapon, (v) => { e.wpL.textContent = v; });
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
    this.show('results', true);
  }
}
export { money };
