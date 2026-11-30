// Keyboard, touch and gamepad merged into one control state.
import { damp } from './util.js';

export class Input {
  constructor() {
    this.keys = {}; this.touch = { left: 0, right: 0, brake: 0, gas: 0, nitro: 0 };
    this.steer = 0; this.throttle = 0; this.brake = 0; this.nitro = false;
    this.queue = [];               // one-shot actions: 'punch', 'kick', 'pause', 'cam'
    this.isTouch = matchMedia('(pointer: coarse)').matches || 'ontouchstart' in window;
    this.autoGas = this.isTouch;
    const act = { KeyJ: 'punch', KeyZ: 'punch', KeyK: 'kick', KeyX: 'kick', KeyP: 'pause', Escape: 'pause', KeyC: 'cam', Enter: 'start' };
    addEventListener('keydown', (e) => {
      if (e.repeat) return;
      this.keys[e.code] = true;
      if (act[e.code]) this.queue.push(act[e.code]);
      if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space'].includes(e.code)) e.preventDefault();
    });
    addEventListener('keyup', (e) => { this.keys[e.code] = false; });
    addEventListener('blur', () => { this.keys = {}; for (const k in this.touch) this.touch[k] = 0; });
    this.padPrev = [];
  }

  bindButton(el, name, oneShot) {
    const down = (e) => { e.preventDefault(); el.classList.add('on'); if (oneShot) this.queue.push(name); else this.touch[name] = 1; try { el.setPointerCapture(e.pointerId); } catch (_) {} };
    const up = (e) => { e.preventDefault(); el.classList.remove('on'); if (!oneShot) this.touch[name] = 0; };
    el.addEventListener('pointerdown', down); el.addEventListener('pointerup', up); el.addEventListener('pointercancel', up); el.addEventListener('lostpointercapture', up);
    el.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  update(dt) {
    const k = this.keys, t = this.touch;
    let st = (k.ArrowRight || k.KeyD ? 1 : 0) - (k.ArrowLeft || k.KeyA ? 1 : 0) + t.right - t.left;
    let th = k.ArrowUp || k.KeyW ? 1 : 0, br = (k.ArrowDown || k.KeyS ? 1 : 0) || t.brake, ni = !!(k.ShiftLeft || k.ShiftRight || k.Space || k.KeyN || t.nitro);
    if (t.gas) th = 1;
    let analog = false;
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    for (const p of pads) {
      if (!p) continue;
      const ax = p.axes[0] || 0;
      if (Math.abs(ax) > 0.12) { st = ax; analog = true; }
      const b = (i) => (p.buttons[i] ? p.buttons[i].value : 0);
      th = Math.max(th, b(7)); br = Math.max(br, b(6)); ni = ni || b(1) > 0.5 || b(5) > 0.5;
      const edge = (i, a) => { const v = b(i) > 0.5; if (v && !this.padPrev[i]) this.queue.push(a); this.padPrev[i] = v; };
      edge(0, 'kick'); edge(2, 'punch'); edge(9, 'pause'); edge(3, 'cam');
      break;
    }
    if (this.autoGas && !br) th = Math.max(th, 1);
    st = Math.max(-1, Math.min(1, st));
    this.steer = analog ? st : damp(this.steer, st, st === 0 ? 9 : 6.5, dt);
    this.throttle = th; this.brake = br; this.nitro = ni;
  }

  take() { const q = this.queue; this.queue = []; return q; }
}
