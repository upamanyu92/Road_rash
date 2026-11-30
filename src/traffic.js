// Civilian traffic: same-direction cars in the right lane, oncoming in the left.
// Every car sits in a numbered slot on a conveyor, so its position is a pure
// function of the route seed and the race clock. Two phones that agree on the
// clock therefore see the same cars without sending any of them over the link.
import * as THREE from 'three';
import { makeCar, CAR_KINDS } from './models.js';
import { mulberry32 } from './util.js';

const T = {};
const _m = new THREE.Matrix4(), _x = new THREE.Vector3(), _y = new THREE.Vector3(), _z = new THREE.Vector3();
const hash = (k, seed) => { const v = Math.sin(k * 127.1 + seed * 311.7) * 43758.5453; return v - Math.floor(v); };
const AHEAD = 1500, BEHIND = 150;

export class Traffic {
  constructor(game) {
    this.game = game; this.cars = []; this.t = 0; this.seed = game.def.seed % 997;
    const d = game.def.traffic, rnd = mulberry32(game.def.seed + 77);
    this.lanes = [];
    for (const dir of [1, -1]) {
      const n = (dir > 0 ? d.same : d.onc) + 1, pool = [];
      for (let i = 0; i < n; i++) {
        const type = rnd() < 0.13 ? 'truck' : CAR_KINDS[(rnd() * (CAR_KINDS.length - 1)) | 0];
        const m = makeCar(type, (rnd() * 10) | 0, game.def.night, !!game.def.wet);
        m.root.visible = false; game.scene.add(m.root);
        const c = { model: m, active: false, s: 0, x: 0, v: 0, dir, halfL: m.halfL, halfW: m.halfW, missed: false, slot: null, wob: rnd() * 9, seen: 0 };
        pool.push(c); this.cars.push(c);
      }
      this.lanes.push({ dir, pool, n, gap: (AHEAD + BEHIND) / (n - 1), v: (d.speed[0] + d.speed[1]) / 2, amp: Math.min(14, (d.speed[1] - d.speed[0]) * 1.6) });
    }
    this.frame = 0; this._virt = [];
  }

  reset() { this.t = 0; for (const c of this.cars) { c.active = false; c.slot = null; c.missed = false; c.model.root.visible = false; } }

  // Position and speed of slot k in a lane at the current clock. Returns false if that car is not on the road.
  _slot(lane, k, out) {
    const t = this.t, len = this.game.track.length, sd = this.seed + (lane.dir > 0 ? 0 : 50);
    const j = hash(k, sd) * lane.gap * 0.5, w = 0.14 + hash(k, sd + 7) * 0.16, ph = hash(k, sd + 13) * 6.283;
    const s0 = k * lane.gap + j;
    if (lane.dir > 0 && s0 < 230) return false;                 // nobody pulls out behind the grid
    const s = s0 + lane.dir * lane.v * t + lane.amp * Math.sin(t * w + ph);
    if (s < 30 || s > len - 70) return false;
    out.s = s; out.v = lane.dir * lane.v + lane.amp * w * Math.cos(t * w + ph);
    return true;
  }

  // Cars a rider has to worry about. Near the camera these are the visible pool cars;
  // elsewhere (AI running far from the local player) they are worked out from the slots.
  near(b) {
    if (Math.abs(b.s - this.game.player.s) < 110) return this.cars;
    const out = this._virt; let n = 0;
    for (const lane of this.lanes) {
      const base = b.s - lane.dir * lane.v * this.t, k0 = Math.floor((base - 120) / lane.gap) - 1, k1 = Math.ceil((base + 120) / lane.gap);
      for (let k = k0; k <= k1; k++) {
        const c = out[n] || (out[n] = { active: true, missed: true, virtual: true });
        if (!this._slot(lane, k, c) || Math.abs(c.s - b.s) > 110) continue;
        const p = lane.pool[((k % lane.n) + lane.n) % lane.n];
        c.dir = lane.dir; c.x = lane.dir * 2.75; c.halfL = p.halfL; c.halfW = p.halfW; c.active = true; n++;
      }
    }
    for (let i = n; i < out.length; i++) out[i].active = false;
    return out;
  }

  update(dt, time, clock) {
    const g = this.game, ps = g.player.s, tr = g.track;
    this.t = clock === undefined ? this.t + dt : clock;
    this.frame++;
    for (const lane of this.lanes) {
      const base = ps - lane.dir * lane.v * this.t;
      const k0 = Math.floor((base - BEHIND - lane.amp) / lane.gap) - 1, k1 = Math.ceil((base + AHEAD + lane.amp) / lane.gap);
      for (let k = k0; k <= k1; k++) {
        const c = lane.pool[((k % lane.n) + lane.n) % lane.n];
        if (c.seen === this.frame) continue;
        if (!this._slot(lane, k, T) || T.s < ps - BEHIND || T.s > ps + AHEAD) continue;
        if (c.slot !== k) { c.slot = k; c.missed = false; }
        c.seen = this.frame; c.s = T.s; c.v = T.v; c.x = lane.dir * 2.75; c.active = true;
      }
    }
    for (const c of this.cars) {
      if (c.seen !== this.frame) { if (c.active) { c.active = false; c.model.root.visible = false; } continue; }
      c.model.root.visible = true;
      const sh = Math.abs(c.s - ps) < 130;
      if (sh !== c.model.shadowOn) { c.model.shadowOn = sh; for (const m of c.model.casters) m.castShadow = sh; }
      const x = c.x + Math.sin(time * 0.5 + c.wob) * 0.18;
      tr.sample(c.s, T);
      const r = c.model.root;
      r.position.set(T.x + T.rx * x, T.y + T.ry * x, T.z + T.rz * x);
      _z.set(T.tx, T.ty, T.tz).multiplyScalar(c.dir).normalize(); _y.set(T.ux, T.uy, T.uz); _x.crossVectors(_y, _z).normalize(); _y.crossVectors(_z, _x);
      r.quaternion.setFromRotationMatrix(_m.makeBasis(_x, _y, _z));
    }
  }

  dispose() { for (const c of this.cars) this.game.scene.remove(c.model.root); }
}
