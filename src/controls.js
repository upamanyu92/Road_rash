// Touch-control customiser: drag each button anywhere, and change size, colour,
// opacity, shadow, glow and the press effect. Settings live in save.ctl.
const $ = (id) => document.getElementById(id);
const IDS = ['tLeft', 'tRight', 'tNitro', 'tKick', 'tPunch', 'tBrake', 'tGas'];
const NAMES = { tLeft: 'STEER LEFT', tRight: 'STEER RIGHT', tNitro: 'NITRO', tKick: 'KICK', tPunch: 'HIT / SWING', tBrake: 'BRAKE', tGas: 'GAS' };
// default colour, then size [w, h, font] on a normal screen and on a short one (see the media query in the page)
const DEF = {
  tLeft: ['#ffffff', [84, 84, 30], [74, 74, 30]], tRight: ['#ffffff', [84, 84, 30], [74, 74, 30]],
  tNitro: ['#6fd3ff', [66, 66, 19], [58, 58, 17]], tKick: ['#ffffff', [66, 66, 19], [58, 58, 17]],
  tPunch: ['#ff4a1f', [80, 80, 19], [70, 70, 19]], tBrake: ['#ffffff', [80, 58, 19], [70, 50, 17]],
  tGas: ['#3cc86e', [92, 92, 24], [80, 80, 21]],
};
const SWATCH = ['#ffffff', '#ff4a1f', '#ff9a1f', '#ffd23a', '#3cc86e', '#6fd3ff', '#4a7bff', '#b06bff', '#ff5fa2'];
const FX = [['steady', 'STEADY'], ['breathe', 'BREATHE'], ['flash', 'FLASH'], ['ripple', 'RIPPLE']];
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const rgb = (hex) => { const n = parseInt(hex.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };

export function cleanCtl(c) {
  const o = { on: false, op: 1, sh: 40, gl: 25, fx: 'flash', b: {} };
  if (c && typeof c === 'object') {
    o.on = !!c.on; o.op = clamp(+c.op || 1, 0.2, 1); o.sh = clamp(+c.sh >= 0 ? +c.sh : 40, 0, 100); o.gl = clamp(+c.gl >= 0 ? +c.gl : 25, 0, 100);
    if (FX.some((f) => f[0] === c.fx)) o.fx = c.fx;
    for (const id of IDS) { const b = c.b && c.b[id]; if (b && isFinite(b.x) && isFinite(b.y)) o.b[id] = { x: clamp(+b.x, 0, 1), y: clamp(+b.y, 0, 1), s: clamp(+b.s || 1, 0.6, 1.8), c: /^#[0-9a-f]{6}$/i.test(b.c) ? b.c : DEF[id][0] }; }
    if (Object.keys(o.b).length < IDS.length) o.on = false;
  }
  return o;
}

export class Controls {
  constructor(game) {
    this.g = game; this.sel = 'tGas'; this.editing = false; this.all = false;
    this.touch = $('touch'); this.app = $('app');
    addEventListener('resize', () => this.apply());
    $('optC').addEventListener('click', (e) => { e.preventDefault(); game.audio.init(); game.audio.click(); this.open(); });
    $('pzCtl').addEventListener('click', (e) => { e.preventDefault(); game.audio.click(); this.open(); });
    $('ceDone').addEventListener('click', () => this.close());
    $('ceReset').addEventListener('click', () => { this.g.save.ctl = cleanCtl(null); this.save(); this.adopt(); this.apply(); this.sync(); });
    $('ceAll').addEventListener('click', () => { this.all = !this.all; this.sync(); });
    $('ceFold').addEventListener('click', () => { $('cePanel').classList.toggle('fold'); $('ceFold').textContent = $('cePanel').classList.contains('fold') ? 'SHOW OPTIONS' : 'HIDE OPTIONS'; });
    for (const [k, id] of [['op', 'ceOp'], ['sh', 'ceSh'], ['gl', 'ceGl']]) $(id).addEventListener('input', (e) => { const v = +e.target.value; this.c[k] = k === 'op' ? v / 100 : v; this.apply(); this.save(); });
    $('ceSize').addEventListener('input', (e) => { const v = +e.target.value / 100; for (const id of this.all ? IDS : [this.sel]) this.c.b[id].s = v; this.apply(); this.save(); });
    const sw = $('ceSw');
    for (const col of SWATCH) { const b = document.createElement('button'); b.style.background = col; b.setAttribute('aria-label', col); b.addEventListener('click', () => { for (const id of this.all ? IDS : [this.sel]) this.c.b[id].c = col; this.apply(); this.save(); this.sync(); }); sw.appendChild(b); }
    const fx = $('ceFx');
    for (const [k, name] of FX) { const b = document.createElement('button'); b.textContent = name; b.dataset.fx = k; b.addEventListener('click', () => { this.c.fx = k; this.apply(); this.save(); this.sync(); }); fx.appendChild(b); }
    // drag (capture phase, so the game's own press handlers never see these touches while editing)
    let drag = null;
    this.touch.addEventListener('pointerdown', (e) => {
      if (!this.editing) return;
      const b = e.target.closest && e.target.closest('button'); if (!b) return;
      e.stopImmediatePropagation(); e.preventDefault();
      this.sel = b.id; try { b.setPointerCapture(e.pointerId); } catch (_) { /* ignore */ }
      const r = b.getBoundingClientRect(); drag = { id: b.id, dx: e.clientX - (r.left + r.width / 2), dy: e.clientY - (r.top + r.height / 2) };
      this.sync(); this.apply();
    }, true);
    this.touch.addEventListener('pointermove', (e) => {
      if (!drag) return;
      const a = this.app.getBoundingClientRect(), p = this.c.b[drag.id];
      p.x = clamp((e.clientX - drag.dx - a.left) / a.width, 0.03, 0.97); p.y = clamp((e.clientY - drag.dy - a.top) / a.height, 0.05, 0.97);
      this.apply();
    });
    const end = () => { if (drag) { drag = null; this.save(); } };
    this.touch.addEventListener('pointerup', end); this.touch.addEventListener('pointercancel', end);
    this.apply();
  }

  get c() { return this.g.save.ctl; }
  save() { this.g.store(); }
  short() { return matchMedia('(max-height:520px)').matches; }

  // turn the stock layout into explicit positions the first time the player edits
  adopt() {
    const c = this.c; if (c.on) return;
    const t = this.touch; t.classList.remove('custom'); for (const id of IDS) $(id).style.cssText = '';
    t.classList.add('edit'); const a = this.app.getBoundingClientRect();
    for (const id of IDS) { const r = $(id).getBoundingClientRect(); c.b[id] = { x: clamp((r.left + r.width / 2 - a.left) / a.width, 0.03, 0.97), y: clamp((r.top + r.height / 2 - a.top) / a.height, 0.05, 0.97), s: 1, c: DEF[id][0] }; }
    c.on = true;
  }

  apply() {
    const t = this.touch, c = this.c; if (!c) return;
    t.classList.toggle('custom', c.on);
    for (const f of FX) t.classList.toggle('fx-' + f[0], c.on && c.fx === f[0]);
    if (!c.on) { for (const id of IDS) $(id).style.cssText = ''; return; }
    const a = this.app.getBoundingClientRect(), si = this.short() ? 2 : 1;
    for (const id of IDS) {
      const p = c.b[id], el = $(id), d = DEF[id][si], w = Math.round(d[0] * p.s), h = Math.round(d[1] * p.s);
      const [r, g, b] = rgb(p.c), sh = c.sh / 100, gl = c.gl / 100;
      const glow = (k) => `0 0 ${Math.round(gl * 26 * k)}px ${Math.round(gl * 5 * k)}px rgba(${r},${g},${b},${Math.min(1, (0.15 + gl * 0.65) * k).toFixed(2)})`;
      const shadow = `0 ${Math.round(sh * 9)}px ${Math.round(sh * 24)}px rgba(0,0,0,${(sh * 0.75).toFixed(2)})`;
      const st = el.style;
      st.width = w + 'px'; st.height = h + 'px'; st.fontSize = Math.round(d[2] * p.s) + 'px';
      st.left = Math.round(clamp(p.x * a.width - w / 2, 0, a.width - w)) + 'px'; st.top = Math.round(clamp(p.y * a.height - h / 2, 0, a.height - h)) + 'px';
      st.opacity = c.op;
      st.setProperty('--bgc', `rgba(${r},${g},${b},.26)`); st.setProperty('--bgon', `rgba(${r},${g},${b},.62)`);
      st.setProperty('--bd', `rgba(${r},${g},${b},.95)`);
      st.setProperty('--tx', `rgb(${Math.round(r + (255 - r) * 0.7)},${Math.round(g + (255 - g) * 0.7)},${Math.round(b + (255 - b) * 0.7)})`);
      st.setProperty('--bs', gl || sh ? [shadow, glow(1)].join(',') : 'none');
      st.setProperty('--bshi', [shadow, glow(1.9)].join(','));
      st.setProperty('--bson', [shadow, glow(2.4)].join(','));
    }
  }

  open() {
    const g = this.g, h = g.hud;
    this.prev = { menu: !h.el.menu.classList.contains('hide'), pause: !h.el.pause.classList.contains('hide'), touch: !this.touch.classList.contains('hide') };
    h.el.menu.classList.add('hide'); h.el.pause.classList.add('hide'); this.touch.classList.remove('hide');
    this.touch.classList.add('edit'); this.adopt(); this.editing = true;
    $('ctlDim').classList.remove('hide'); $('ctlEd').classList.remove('hide');
    this.apply(); this.sync();
  }
  close() {
    const h = this.g.hud; this.editing = false;
    this.touch.classList.remove('edit'); $('ctlDim').classList.add('hide'); $('ctlEd').classList.add('hide');
    h.el.menu.classList.toggle('hide', !this.prev.menu); h.el.pause.classList.toggle('hide', !this.prev.pause); this.touch.classList.toggle('hide', !this.prev.touch);
    this.save();
  }

  sync() {
    const c = this.c, p = c.b[this.sel];
    for (const id of IDS) $(id).classList.toggle('sel', id === this.sel);
    $('ceName').textContent = this.all ? 'ALL BUTTONS' : NAMES[this.sel];
    $('ceAll').classList.toggle('on', this.all); $('ceAll').textContent = this.all ? 'EDITING ALL' : 'EDIT ALL';
    $('ceSize').value = Math.round(p.s * 100); $('ceOp').value = Math.round(c.op * 100); $('ceSh').value = c.sh; $('ceGl').value = c.gl;
    for (const b of $('ceSw').children) b.classList.toggle('on', b.getAttribute('aria-label') === p.c);
    for (const b of $('ceFx').children) b.classList.toggle('on', b.dataset.fx === c.fx);
  }
}
