// A Biker is the player, a rival or a cop. Simulation runs in track space
// (s = distance along the road, x = metres right of the centre line) and is
// projected to 3D each frame.
import * as THREE from 'three';
import { clamp, lerp, damp } from './util.js';
import { makeBiker, setWeaponMesh, disposeBiker, MORPH, HEAD_RIDE, HEAD_RUN, HAND_REST, HAND_PUNCH } from './models.js';
import { RH } from './track.js';

const T = {}, T2 = {};
const _mat = new THREE.Matrix4(), _q = new THREE.Quaternion();
const _vx = new THREE.Vector3(), _vy = new THREE.Vector3(), _vz = new THREE.Vector3(), _d = new THREE.Vector3();
const AX = new THREE.Vector3(1, 0, 0), AY = new THREE.Vector3(0, 1, 0);

const REACH = { fist: 1.6, club: 2.0, chain: 2.45, baton: 1.95, kick: 1.8 };
const DMG = { fist: 12, club: 20, chain: 25, baton: 15, kick: 7 };
const GRAV = 20;

export class Biker {
  constructor(game, o) {
    this.game = game; this.o = o;
    this.isPlayer = !!o.isPlayer; this.isCop = !!o.isCop; this.name = o.name;
    this.vmax = o.vmax; this.accel = o.accel; this.handling = o.handling || 1; this.aggr = o.aggr || 0;
    this.maxHealth = o.health || 100;
    this.model = makeBiker(o, game.def.night);
    game.scene.add(this.model.root);
    this.weapon = null; this.setWeapon(o.weapon || null);
    this.reset(0, 0);
  }

  setWeapon(w) { this.weapon = w; setWeaponMesh(this.model, w); }

  reset(s, x) {
    Object.assign(this, {
      s, x, v: 0, vx: 0, pushVx: 0, drift: 0, lean: 0, yaw: 0, pitch: 0, y: 0, vy: 0, air: 0, airborne: false, airT: 0, gvyPrev: 0,
      state: 'ride', stT: 0, health: this.maxHealth, atk: null, atkCd: 0, inv: 0, hitT: 0, regenT: 0, finished: false, finishPos: 0,
      nitro: 1, nitroOn: false, dmg: 0, scrape: 0, steerIn: 0, accelNow: 0, crashes: 0, out: false, draft: 0, finishT: 0,
      laneX: x, laneT: 2 + Math.random() * 4, engT: 0, engCd: 4 + Math.random() * 6, sPrev: s, runPhase: 0, runDir: 1, wheel: 0,
      rs: s, rx: x, ry: 0, rvs: 0, rvx: 0, rvy: 0, rang: 0, rspin: 0, bikeRollT: 0, bikeSpin: 0,
    });
    this._attach();
    this.game.track.sample(s, T); this.y = this.game.groundY(T, x);
  }

  _attach() {
    const m = this.model;
    if (m.rider.parent !== m.tilt) m.tilt.add(m.rider);
    m.rider.position.set(0, 0, 0); m.rider.quaternion.identity(); m.body.position.set(0, 0, 0); m.body.rotation.set(0, 0, 0);
    m.helmet.rotation.z = 0; m.patch.visible = true;
    m.helmet.position.copy(HEAD_RIDE); m.helmet.rotation.x = 0.22;
    for (const k in MORPH) { m.jacket.morphTargetInfluences[MORPH[k]] = 0; m.dark.morphTargetInfluences[MORPH[k]] = 0; }
    m.weapon.visible = !!this.weapon;
  }

  // ------------------------------------------------------------ riding
  ridePlayer(dt, inp) {
    const g = this.game; g.track.sample(this.s, T);
    const off = Math.abs(this.x) > RH + 0.2;
    const nitroOn = inp.nitro && this.nitro > 0.02 && this.v > 8 && !this.airborne;
    if (nitroOn && !this.nitroOn) g.audio.nitro();
    this.nitro = nitroOn ? Math.max(0, this.nitro - dt * 0.24) : Math.min(1, this.nitro + dt * 0.028);
    this.nitroOn = nitroOn;
    // slipstream: tuck in behind another rider for a tow
    let tow = 0;
    if (this.v > 28) for (const o of g.bikers) {
      if (o === this || o.out || o.state !== 'ride') continue;
      const ds = o.s - this.s;
      if (ds > 2.5 && ds < 24 && Math.abs(o.x - this.x) < 1.3) tow = Math.max(tow, 1 - (ds - 2.5) / 21.5);
    }
    this.draft = damp(this.draft, tow, tow > this.draft ? 2.5 : 4, dt);
    const vmax = this.vmax * (nitroOn ? 1.24 : 1) * (1 - this.dmg * 0.0016) * (1 + this.draft * 0.07);
    let a = 0;
    if (!this.airborne) {
      if (inp.throttle > 0) a += this.accel * inp.throttle * (nitroOn ? 1.9 : 1) * (1 + this.draft * 0.35) * Math.max(0, 1 - Math.pow(this.v / vmax, 2.4));
      else a -= 1.2 + this.v * 0.035;
      if (this.v > vmax) a -= (this.v - vmax) * 0.8;
      if (inp.brake > 0) a -= 27 * inp.brake;
      a -= 9.81 * T.ty * 0.55;
      if (off) { const lim = this.vmax * 0.5; a -= 2.5; if (this.v > lim) a -= (this.v - lim) * 1.5; }
    }
    this.accelNow = a; this.braking = inp.brake > 0;
    this.v = Math.max(0, this.v + a * dt);
    const sf = clamp(this.v / 10, 0, 1), rate = lerp(7, 10.5, clamp(this.v / 60, 0, 1)) * this.handling * (off ? 0.7 : 1);
    // the bike has to roll into a turn: steering response gets heavier with speed
    if (!this.airborne) this.vx = damp(this.vx, inp.steer * rate * sf, lerp(8.5, 5.2, clamp(this.v / 70, 0, 1)), dt);
    // bends push the bike wide with the square of speed: carry too much and you run out of road
    this.drift = this.airborne ? 0 : T.curv * this.v * this.v * 0.096;
    this.sliding = Math.abs(this.drift) > 4.6 && !off;
    this.steerIn = inp.steer;
  }

  rideAI(dt) {
    const g = this.game, p = g.player; g.track.sample(this.s, T);
    let vT = this.vmax;
    const gap = p.s - this.s;
    if (!this.isCop) { if (gap > 140) vT *= 1.08; else if (gap < -260) vT *= 0.9; else if (gap < -120) vT *= 0.96; }
    vT *= 1 - Math.min(0.2, Math.abs(T.curv) * 16);
    if (this.finished) vT = 16;
    this.laneT -= dt;
    if (this.laneT <= 0) { this.laneT = 3 + Math.random() * 6; this.laneX = (Math.random() * 2 - 1) * 3.9; }
    let tx = this.laneX, brake = false;
    const look = 14 + this.v * 0.9;
    for (const c of g.traffic.cars) {
      if (!c.active) continue;
      const ds = c.s - this.s;
      if (c.dir < 0) {
        if (ds > 0 && ds < 60 + (this.v - c.v) * 2.2 && Math.abs(c.x - tx) < c.halfW + 1.3) tx = c.x + c.halfW + 1.6;
      } else if (ds > -2 && ds < look && this.v > c.v - 2 && Math.abs(c.x - tx) < c.halfW + 1.2) {
        const left = c.x - c.halfW - 1.5, right = c.x + c.halfW + 1.5;
        tx = right < RH - 0.8 ? right : left;
        if (ds < 9 && Math.abs(c.x - this.x) < c.halfW + 0.7) brake = true;
      }
    }
    // pick a fight with the player
    const dsP = p.s - this.s, dxP = p.x - this.x;
    this.engCd -= dt;
    const canFight = p.state === 'ride' && !p.finished && !this.finished && g.phase === 'race' && (this.isCop || this.aggr > 0.2);
    if (canFight && Math.abs(dsP) < 14 && this.engCd <= 0 && this.engT <= 0 && (this.isCop || Math.random() < this.aggr * dt * 1.3)) this.engT = this.isCop ? 8 : 3 + Math.random() * 4;
    if (this.engT > 0 || this.isCop) {
      this.engT -= dt;
      if (this.engT <= 0) this.engCd = 5 + Math.random() * 7;
      if (canFight && Math.abs(dsP) < 16) {
        const side = dxP >= 0 ? -1 : 1;
        tx = p.x + side * 1.15;
        vT = clamp(p.v + dsP * 1.6, this.v - 12, this.vmax * 1.08);
        const reach = REACH[this.weapon || 'fist'];
        if (Math.abs(dsP) < 1.5 && Math.abs(dxP) > 0.45 && Math.abs(dxP) < reach && this.atkCd <= 0 && !this.atk && p.inv <= 0) {
          if (Math.random() < (0.6 + this.aggr) * dt * 2.4) this.attack(Math.random() < 0.22 ? 'kick' : 'punch', dxP > 0 ? 1 : -1);
        }
      }
    }
    if (this.isCop && g.phase === 'race') {
      // police shadow the player: close fast from behind, brake hard when ahead, park beside a downed rider
      const riding = p.state === 'ride', d = (riding ? p.s : p.rs) - this.s;
      vT = clamp((riding ? p.v : 0) + Math.sign(d) * Math.sqrt(32 * Math.max(0, Math.abs(d) - 1.5)), 0, this.vmax);
      if (!riding) tx = p.rx + 1.6;
    }
    tx = clamp(tx, -RH + 0.6, RH - 0.6);
    this.vx = damp(this.vx, clamp((tx - this.x) * 2.2, -5.5, 5.5), 5, dt);
    const acc = brake ? -22 : clamp((vT - this.v) * (this.isCop ? 3 : 1.5), this.isCop ? -26 : -14, this.accel);
    this.v = Math.max(0, this.v + acc * dt);
    this.drift = 0; this.steerIn = clamp(this.vx / 6, -1, 1); this.accelNow = acc; this.braking = brake;
  }

  integrate(dt) {
    const g = this.game, tr = g.track;
    this.sPrev = this.s;
    this.s = Math.min(tr.length - 30, this.s + this.v * dt);
    this.x += (this.vx + this.drift + this.pushVx) * dt;
    this.pushVx = damp(this.pushVx, 0, 4.5, dt);
    this.scrape = Math.max(0, this.scrape - dt * 6);
    const W = g.world.walls, hw = 0.38;
    if (W.L !== null && this.x < -W.L + hw) { if (this._wall(-1, -W.L + hw, dt)) return; }
    if (W.R !== null && this.x > W.R - hw) { if (this._wall(1, W.R - hw, dt)) return; }
    if (Math.abs(this.x) > 26) { this.x = Math.sign(this.x) * 26; this.vx = 0; }
    if (!this.isPlayer && Math.abs(this.x) > RH + 1.6) { this.crash('offroad', Math.sign(this.x) * 2); return; }

    tr.sample(this.s, T);
    const gy = g.groundY(T, this.x), gvy = this.v * T.ty;
    if (this.airborne) {
      this.vy -= GRAV * dt; this.y += this.vy * dt; this.airT += dt;
      if (this.y <= gy) {
        this.y = gy; this.airborne = false;
        g.onLand(this, gvy - this.vy, this.airT);
      }
    } else {
      if (this.isPlayer && this.v > 34 && Math.abs(this.x) < RH && this.gvyPrev - gvy > GRAV * dt) {
        this.airborne = true; this.airT = 0; this.vy = this.gvyPrev; this.y += this.vy * dt;
        if (this.y < gy) { this.y = gy; this.airborne = false; }
      } else this.y = gy;
    }
    this.gvyPrev = gvy; this.air = this.y - gy;

    const leanT = clamp(this.steerIn * 0.5 * clamp(this.v / 15, 0, 1) - Math.atan(T.curv * this.v * this.v / 9.81) * 0.62, -0.8, 0.8);
    this.lean = damp(this.lean, leanT, 6, dt);
    this.yaw = damp(this.yaw, Math.atan2(this.vx + this.pushVx, Math.max(this.v, 8)), 10, dt);
    const pt = this.airborne ? clamp(this.vy * 0.02, -0.3, 0.25) : this.accelNow > 0 ? clamp(this.accelNow / 26, 0, 1) * 0.09 * (1 - clamp(this.v / 45, 0, 1)) : clamp(this.accelNow / 26, -1, 0) * 0.04;
    this.pitch = damp(this.pitch, pt, 8, dt);

    if (this.isPlayer && Math.abs(this.x) > RH + 0.3 && this.v > 5) {
      const b = (this.s / 30) | 0;
      for (let k = b - 1; k <= b + 1; k++) {
        const list = g.world.obst[k]; if (!list) continue;
        for (const o of list) {
          if (o.s > this.sPrev - 0.9 - o.r && o.s < this.s + 0.9 + o.r && Math.abs(o.x - this.x) < 0.42 + o.r) { this.crash('obstacle', -Math.sign(this.x) * 1.5); return; }
        }
      }
    }
    if (!this.finished && this.s >= tr.finish) { this.finished = true; g.onFinish(this); }
  }

  _wall(side, xc, dt) {
    const g = this.game, vlat = (this.vx + this.drift + this.pushVx) * side;
    this.x = xc;
    if (vlat > 8 && this.v > 28) { this.crash('wall', -side * 2.5); return true; }
    this.vx = -side * clamp(vlat * 0.3, 0.5, 2.5); this.pushVx = 0;
    if (this.v > 6) {
      this.v *= Math.exp(-0.45 * dt); this.scrape = 1;
      g.onScrape(this, side, dt);
    }
    return false;
  }

  // ------------------------------------------------------------ combat
  attack(type, side) {
    if (this.atk || this.state !== 'ride') return;
    this.atk = { type, side, t: 0, dur: type === 'kick' ? 0.44 : 0.34, hit: false };
    this.game.onSwing(this);
  }

  _combat(dt) {
    if (this.inv > 0) this.inv -= dt;
    if (this.hitT > 0) this.hitT -= dt;
    if (this.regenT > 0) this.regenT -= dt; else if (this.isPlayer && this.state === 'ride') this.health = Math.min(this.maxHealth, this.health + dt * 3);
    const a = this.atk;
    if (!a) { this.atkCd -= dt; return; }
    a.t += dt;
    if (!a.hit && a.t >= a.dur * 0.42) { a.hit = true; this._resolve(a); }
    if (a.t >= a.dur) { this.atk = null; this.atkCd = this.isPlayer ? 0.06 : 0.9 + Math.random() * 1.3; }
  }

  _resolve(a) {
    const g = this.game, kick = a.type === 'kick', reach = kick ? REACH.kick : REACH[this.weapon || 'fist'];
    let best = null, bd = 1e9;
    for (const o of g.bikers) {
      if (o === this || o.state !== 'ride' || o.inv > 0 || o.out) continue;
      if (!this.isPlayer && !o.isPlayer) continue;
      const ds = o.s - this.s, dx = (o.x - this.x) * a.side;
      if (Math.abs(ds) < 1.8 && dx > 0.3 && dx < reach) { const d = Math.abs(ds) + dx; if (d < bd) { bd = d; best = o; } }
    }
    if (!best) return;
    let dmg = kick ? DMG.kick : DMG[this.weapon || 'fist'];
    dmg *= this.isPlayer ? 1.3 : 0.8;
    best.takeHit(dmg, a.side, kick ? 5.8 : 1.9, this, kick);
  }

  takeHit(dmg, side, push, by, kick) {
    this.health -= dmg; this.pushVx += side * push; this.hitT = 0.25; this.regenT = 4;
    if (!this.isPlayer) { this.engT = Math.max(this.engT, 2.5); this.engCd = 0; }
    this.game.onHit(by, this, dmg, kick);
    if (this.health <= 0) { this.health = 0; this.crash('ko', side * 3.2, by); }
  }

  // ------------------------------------------------------------- crash
  crash(cause, kickX = 0, by = null) {
    if (this.state !== 'ride') return;
    const g = this.game, m = this.model;
    this.state = 'crash'; this.stT = 0; this.atk = null; this.nitroOn = false; this.airborne = false; this.crashes++;
    this.rs = this.s; this.rx = this.x; this.ry = 1.0 + this.air; this.rvs = this.v * 0.82; this.rvx = (this.vx + this.pushVx) * 0.5 + kickX;
    this.rvy = 3.5 + Math.min(6, this.v * 0.07); this.rang = 0; this.rspin = clamp(this.v * 0.2, 4, 13);
    this.bikeRollT = (kickX >= 0 ? -1 : 1) * 1.42; this.bikeSpin = (Math.random() - 0.5) * 3;
    this.vx = -kickX * 0.4; this.pushVx = 0; this.drift = 0;
    g.scene.add(m.rider); m.body.position.set(0, -1.0, 0.1); m.body.rotation.set(0, 0, 0); m.helmet.rotation.z = 0; m.weapon.visible = false; m.patch.visible = false;
    g.onCrash(this, cause, by);
  }

  _crashed(dt) {
    const g = this.game, W = g.world.walls;
    this.v = Math.max(0, this.v - (14 + this.v * 0.25) * dt);
    this.s = Math.min(g.track.length - 30, this.s + this.v * dt); this.x += this.vx * dt; this.vx = damp(this.vx, 0, 2, dt);
    const limL = W.L !== null ? W.L - 0.5 : 13, limR = W.R !== null ? W.R - 0.5 : 13;
    this.x = clamp(this.x, -limL, limR);
    this.lean = damp(this.lean, this.state === 'mount' ? 0 : this.bikeRollT, 9, dt);
    this.yaw += this.bikeSpin * dt * clamp(this.v / 20, 0, 1); this.pitch = damp(this.pitch, 0, 6, dt);
    if (this.v > 3) g.onSlide(this, dt);
    this.stT += dt;
    if (this.state === 'crash') {
      this.rvy -= GRAV * dt; this.ry += this.rvy * dt; this.rs += this.rvs * dt; this.rx += this.rvx * dt;
      if (this.ry <= 0.32) {
        this.ry = 0.32;
        if (this.rvy < -3) { this.rvy = -this.rvy * 0.32; g.onBodyHit(this); } else this.rvy = 0;
        this.rvs = Math.max(0, this.rvs - (13 + this.rvs * 0.6) * dt); this.rvx = damp(this.rvx, 0, 3, dt);
      }
      this.rx = clamp(this.rx, -limL, limR);
      this.rang += this.rspin * dt * clamp(this.rvs / 8, 0.12, 1);
      if ((this.rvs < 1.2 && this.ry <= 0.33 && this.v < 1.5) || this.stT > 4.5) { this.state = 'down'; this.stT = 0; }
    } else if (this.state === 'down') {
      if (this.stT > (this.isPlayer ? 0.5 : 0.9)) { this.state = 'run'; this.stT = 0; }
    } else if (this.state === 'run') {
      const ds = this.s - this.rs, dx = this.x - this.rx, d = Math.hypot(ds, dx), sp = Math.max(8.5, d / 1.5);
      if (d < 1.0 || this.stT > 4) { this.state = 'mount'; this.stT = 0; }
      else { this.rs += ds / d * sp * dt; this.rx += dx / d * sp * dt; this.runDir = ds >= 0 ? 1 : -1; this.runPhase += dt * 13; }
    } else if (this.state === 'mount') {
      if (this.stT > 0.38) this._remount();
    }
  }

  _remount() {
    this.state = 'ride'; this.v = 0; this.vx = 0; this.pushVx = 0; this.lean = 0; this.yaw = 0; this.inv = 1.6; this.gvyPrev = 0;
    if (Math.abs(this.x) > RH - 0.7) this.x = Math.sign(this.x) * (RH - 0.9);
    this.health = Math.max(this.health, this.maxHealth * (this.isPlayer ? 0.6 : 0.5));
    this._attach();
    this.game.onRemount(this);
  }

  update(dt, inp) {
    if (this.out) return;
    if (this.state === 'ride') {
      if (this.isPlayer && !this.finished && inp) this.ridePlayer(dt, inp); else this.rideAI(dt);
      this.integrate(dt);
    } else this._crashed(dt);
    this._combat(dt);
  }

  // ----------------------------------------------------------- visuals
  sync(dt, time, visible) {
    const g = this.game, tr = g.track, m = this.model;
    m.root.visible = visible; if (m.rider.parent !== m.tilt) m.rider.visible = visible;
    if (!visible) return;
    const sh = Math.abs(this.s - g.player.s) < 90;
    if (sh !== m.shadowOn) { m.shadowOn = sh; for (const x of m.casters) x.castShadow = sh; }
    tr.sample(this.s, T);
    const gy = g.groundY(T, this.x), riding = this.state === 'ride';
    m.root.position.set(T.x + T.rx * this.x, riding ? this.y : gy, T.z + T.rz * this.x);
    _vz.set(T.tx, T.ty, T.tz).normalize(); _vy.set(T.ux, T.uy, T.uz); _vx.crossVectors(_vy, _vz).normalize(); _vy.crossVectors(_vz, _vx);
    _mat.makeBasis(_vx, _vy, _vz); m.root.quaternion.setFromRotationMatrix(_mat);
    m.root.quaternion.multiply(_q.setFromAxisAngle(AY, -this.yaw)).multiply(_q.setFromAxisAngle(AX, -this.pitch));
    m.tilt.rotation.z = this.lean; m.tilt.position.y = riding ? 0 : Math.abs(Math.sin(this.lean)) * 0.2;
    this.wheel += this.v * dt / 0.31; m.rimF.rotation.x = this.wheel; m.rimR.rotation.x = this.wheel;
    m.blob.visible = this.air < 3; m.blob.material.opacity; m.blob.position.y = 0.03 - this.air;
    if (this.isPlayer) { const b = this.braking ? 1 : 0.3; m.tailMat.color.setRGB((m.night ? 5 : 2.2) * b + 0.4, 0.06, 0.03); }
    if (m.cop) {
      const on = Math.sin(time * 16) > 0, live = this.state === 'ride';
      m.cop.red.color.setRGB(on && live ? 9 : 0.3, 0, 0); m.cop.blue.color.setRGB(0, on || !live ? 0.02 : 0.6, on || !live ? 0.3 : 12);
      const k = live ? (m.night ? 0.5 : 0.16) : 0; m.cop.pool.color.setRGB(on ? k : 0, 0, on ? 0 : k * 1.3);
    }

    const ji = m.jacket.morphTargetInfluences, di = m.dark.morphTargetInfluences;
    if (riding) {
      const a = this.atk; let w = 0, key = null, sg = -1;
      if (a) { w = Math.pow(Math.sin(Math.PI * clamp(a.t / a.dur, 0, 1)), 0.6); sg = a.side > 0 ? -1 : 1; key = (a.type === 'kick' ? 'kick' : 'punch') + (a.side > 0 ? 'R' : 'L'); }
      for (const k in MORPH) { const v = k === key ? w : 0; ji[MORPH[k]] = v; di[MORPH[k]] = v; }
      // hang off the inside of the bike and keep the head level, like a racer through a bend
      const tuck = clamp(this.v / 70, 0, 1);
      m.body.position.set(-this.lean * 0.17, -tuck * 0.02, tuck * 0.03); m.body.rotation.z = this.lean * 0.16; m.body.rotation.x = tuck * 0.07;
      m.helmet.rotation.z = -this.lean * 0.62;
      if (this.weapon) {
        const punching = a && a.type !== 'kick', hk = punching ? sg : -1, hw = punching ? w : 0;
        m.weapon.position.lerpVectors(HAND_REST[hk], HAND_PUNCH[hk], hw);
        _d.set(hk * 0.95 * hw, 0.3 + 0.1 * hw, 0.95 * (1 - hw) + 0.05).normalize();
        m.weapon.quaternion.setFromUnitVectors(AY, _d);
      }
      return;
    }
    // rider is off the bike
    tr.sample(this.rs, T2);
    const ry = g.groundY(T2, this.rx), px = T2.x + T2.rx * this.rx, pz = T2.z + T2.rz * this.rx;
    _vz.set(T2.tx, T2.ty, T2.tz).normalize(); _vy.set(0, 1, 0); _vx.crossVectors(_vy, _vz).normalize(); _vz.crossVectors(_vx, _vy);
    let run = 0;
    if (this.state === 'crash') {
      m.rider.position.set(px, ry + this.ry + 0.25, pz); m.body.position.set(0, -1.0, 0.1);
      _mat.makeBasis(_vx, _vy, _vz); m.rider.quaternion.setFromRotationMatrix(_mat).multiply(_q.setFromAxisAngle(AX, this.rang));
    } else if (this.state === 'down') {
      m.rider.position.set(px, ry + 0.3, pz); m.body.position.set(0, -1.0, 0.1);
      _mat.makeBasis(_vx, _vy, _vz); m.rider.quaternion.setFromRotationMatrix(_mat).multiply(_q.setFromAxisAngle(AX, -Math.PI / 2));
    } else {
      run = this.state === 'mount' ? 1 - clamp(this.stT / 0.38, 0, 1) : 1;
      const bob = Math.abs(Math.sin(this.runPhase)) * 0.07 * run;
      m.body.position.set(0, 0, 0);
      if (this.state === 'mount') {
        const f = clamp(this.stT / 0.38, 0, 1); m.rider.position.set(lerp(px, m.root.position.x, f), lerp(ry, m.root.position.y, f) + bob, lerp(pz, m.root.position.z, f));
        m.rider.quaternion.slerp(m.root.quaternion, f);
      } else {
        m.rider.position.set(px, ry + bob, pz);
        if (this.runDir < 0) { _vx.negate(); _vz.negate(); }
        _mat.makeBasis(_vx, _vy, _vz); m.rider.quaternion.setFromRotationMatrix(_mat);
      }
    }
    const wA = (0.5 + 0.5 * Math.sin(this.runPhase)) * run, wB = run - wA;
    for (const k in MORPH) { ji[MORPH[k]] = 0; di[MORPH[k]] = 0; }
    ji[MORPH.runA] = di[MORPH.runA] = wA; ji[MORPH.runB] = di[MORPH.runB] = wB;
    m.helmet.position.lerpVectors(HEAD_RIDE, HEAD_RUN, run);
    m.helmet.rotation.x = 0.22 * (1 - run);
  }

  dispose() { disposeBiker(this.model); }
}
