// Civilian traffic: same-direction cars in the right lane, oncoming in the left.
import * as THREE from 'three';
import { makeCar, CAR_KINDS } from './models.js';
import { lerp } from './util.js';

const T = {};
const _m = new THREE.Matrix4(), _x = new THREE.Vector3(), _y = new THREE.Vector3(), _z = new THREE.Vector3();

export class Traffic {
  constructor(game) {
    this.game = game; this.cars = [];
    const d = game.def.traffic, n = d.same + d.onc;
    for (let i = 0; i < n; i++) {
      const q = Math.random(), type = q < 0.13 ? 'truck' : CAR_KINDS[(Math.random() * (CAR_KINDS.length - 1)) | 0];
      const m = makeCar(type, (Math.random() * 10) | 0, game.def.night);
      m.root.visible = false; game.scene.add(m.root);
      this.cars.push({ model: m, active: false, s: 0, x: 0, v: 0, dir: i < d.same ? 1 : -1, halfL: m.halfL, halfW: m.halfW, slowT: 0, missed: false, wob: Math.random() * 9, base: 0 });
    }
    this.timer = 0;
  }

  reset() { for (const c of this.cars) { c.active = false; c.model.root.visible = false; } this.timer = 0; this.fill(true); }

  _spawn(c, first) {
    const g = this.game, ps = g.player.s, d = g.def.traffic;
    const s = ps + (first ? lerp(260, 1500, Math.random()) : lerp(c.dir > 0 ? 420 : 620, c.dir > 0 ? 900 : 1250, Math.random()));
    if (s > g.track.length - 80 || s < 40) return false;
    for (const o of this.cars) if (o.active && o.dir === c.dir && Math.abs(o.s - s) < 70) return false;
    c.s = s; c.base = c.dir * lerp(d.speed[0], d.speed[1], Math.random()) * (c.model.type === 'truck' ? 0.85 : 1);
    c.v = c.base; c.x = c.dir * 2.75; c.active = true; c.slowT = 0; c.missed = false; c.model.root.visible = true;
    return true;
  }

  fill(first) { for (const c of this.cars) if (!c.active) this._spawn(c, first); }

  update(dt, time) {
    const g = this.game, ps = g.player.s, tr = g.track;
    this.timer -= dt;
    if (this.timer <= 0) { this.timer = 0.5; this.fill(false); }
    for (const c of this.cars) {
      if (!c.active) continue;
      if (c.slowT > 0) { c.slowT -= dt; c.v = c.base * 0.35; } else c.v += (c.base - c.v) * Math.min(1, dt * 0.8);
      c.s += c.v * dt;
      if (c.s < ps - 150 || c.s > ps + 1700 || c.s > tr.length - 60 || c.s < 20) { c.active = false; c.model.root.visible = false; continue; }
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
