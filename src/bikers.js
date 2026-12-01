// A Biker is the player, a rival or a cop. Simulation runs in track space
// (s = distance along the road, x = metres right of the centre line) and is
// projected to 3D each frame.
import * as THREE from 'three';
import { clamp, lerp, damp, smoothstep } from './util.js';
import { makeBiker, setWeaponMesh, setPatch, disposeBiker, MORPH, HEAD_RIDE, HEAD_TUCK, HEAD_RUN, HAND_AT } from './models.js';
import { RH } from './track.js';
import { WEAPONS, FIST, KICK } from './config.js';

const T = {}, T2 = {};
const _mat = new THREE.Matrix4(), _q = new THREE.Quaternion();
const _vx = new THREE.Vector3(), _vy = new THREE.Vector3(), _vz = new THREE.Vector3(), _d = new THREE.Vector3();
const AX = new THREE.Vector3(1, 0, 0), AY = new THREE.Vector3(0, 1, 0);

const GRAV = 20;
const STATES = ['ride', 'crash', 'down', 'run', 'mount', 'dead'];
const WCODE = [null, 'chain', 'bat', 'machete', 'katana', 'baton'];
const r2 = (v) => Math.round(v * 100) / 100;

export class Biker {
  constructor(game, o) {
    this.game = game; this.o = o;
    this.isPlayer = !!o.isPlayer; this.isCop = !!o.isCop; this.name = o.name;
    this.human = this.isPlayer || !!o.human;      // a person, here or on another phone
    this.remote = !!o.remote;                     // simulated on another phone; we only display it
    this.id = o.id === undefined ? -1 : o.id;
    this.vmax = o.vmax; this.accel = o.accel; this.handling = o.handling || 1; this.aggr = o.aggr || 0;
    this.maxHealth = o.health || 100; this.armor = o.armor || 0; this.nitroCap = 1 + (o.nitroCap || 0);
    this.net = null; this.atkSeq = 0; this.headYaw = 0;
    this.model = makeBiker(o, game.def.night, !!game.def.wet);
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
      rs: s, rx: x, ry: 0, rvs: 0, rvx: 0, rvy: 0, rang: 0, rspin: 0, bikeRollT: 0, bikeSpin: 0, dead: false, dazed: 0, rollYaw: 1.2, lastWeaponHit: null,
    });
    this.net = null;
    this._attach();
    this.game.track.sample(s, T); this.y = this.game.groundY(T, x);
  }

  _attach() {
    const m = this.model;
    if (m.rider.parent !== m.tilt) m.tilt.add(m.rider);
    m.rider.position.set(0, 0, 0); m.rider.quaternion.identity(); m.body.position.set(0, 0, 0); m.body.rotation.set(0, 0, 0);
    m.helmet.rotation.set(0.16, 0, 0); m.patch.visible = true;
    m.helmet.position.copy(HEAD_RIDE);
    for (const mm of m.morphs) mm.morphTargetInfluences.fill(0);
    m.weapon.visible = !!this.weapon;
  }

  // ------------------------------------------------------------ riding
  ridePlayer(dt, inp) {
    const g = this.game; g.track.sample(this.s, T);
    const off = Math.abs(this.x) > RH + 0.2;
    const nitroOn = inp.nitro && this.nitro > 0.02 && this.v > 8 && !this.airborne;
    if (nitroOn && !this.nitroOn) g.audio.nitro();
    this.nitro = nitroOn ? Math.max(0, this.nitro - dt * 0.24 / this.nitroCap) : Math.min(1, this.nitro + dt * 0.028);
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
      if (inp.brake > 0) a -= (g.def.wet ? 23 : 27) * inp.brake;
      a -= 9.81 * T.ty * 0.55;
      if (off) { const lim = this.vmax * 0.5; a -= 2.5; if (this.v > lim) a -= (this.v - lim) * 1.5; }
    }
    this.accelNow = a; this.braking = inp.brake > 0;
    this.v = Math.max(0, this.v + a * dt);
    const sf = clamp(this.v / 10, 0, 1), rate = lerp(7, 10.5, clamp(this.v / 60, 0, 1)) * this.handling * (off ? 0.7 : 1);
    // the bike has to roll into a turn: steering response gets heavier with speed
    if (!this.airborne) this.vx = damp(this.vx, inp.steer * rate * sf, lerp(8.5, 5.2, clamp(this.v / 70, 0, 1)), dt);
    // bends push the bike wide with the square of speed: carry too much and you run out of road
    this.drift = this.airborne ? 0 : T.curv * this.v * this.v * (g.def.wet ? 0.106 : 0.096);
    this.sliding = Math.abs(this.drift) > 4.6 && !off;
    this.steerIn = inp.steer;
  }

  rideAI(dt) {
    const g = this.game, p = g.targetFor(this); g.track.sample(this.s, T);
    let vT = this.vmax;
    const gap = p.s - this.s;
    if (!this.isCop) { if (gap > 140) vT *= 1.08; else if (gap < -260) vT *= 0.9; else if (gap < -120) vT *= 0.96; }
    vT *= 1 - Math.min(0.2, Math.abs(T.curv) * 16);
    if (this.finished) vT = 16;
    this.laneT -= dt;
    if (this.laneT <= 0) { this.laneT = 3 + Math.random() * 6; this.laneX = (Math.random() * 2 - 1) * 3.9; }
    let tx = this.laneX, brake = false;
    const look = 14 + this.v * 0.9;
    for (const c of g.traffic.near(this)) {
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
    const canFight = p.state === 'ride' && !p.finished && !this.finished && g.racing && (this.isCop || this.aggr > 0.2);
    if (canFight && Math.abs(dsP) < 14 && this.engCd <= 0 && this.engT <= 0 && (this.isCop || Math.random() < this.aggr * dt * 1.3)) this.engT = this.isCop ? 8 : 3 + Math.random() * 4;
    if (this.engT > 0 || this.isCop) {
      this.engT -= dt;
      if (this.engT <= 0) this.engCd = 5 + Math.random() * 7;
      if (canFight && Math.abs(dsP) < 16) {
        const side = dxP >= 0 ? -1 : 1;
        tx = p.x + side * 1.15;
        vT = clamp(p.v + dsP * 1.6, this.v - 12, this.vmax * 1.08);
        const reach = this.weapon ? WEAPONS[this.weapon].reach : FIST.reach;
        if (Math.abs(dsP) < 1.5 && Math.abs(dxP) > 0.45 && Math.abs(dxP) < reach && this.atkCd <= 0 && !this.atk && p.inv <= 0) {
          if (Math.random() < (0.6 + this.aggr) * dt * 2.4) this.attack(Math.random() < (this.weapon ? 0.1 : 0.22) ? 'kick' : 'punch', dxP > 0 ? 1 : -1);
        }
      }
    }
    if (this.isCop && g.racing) {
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
    const w = type === 'kick' ? null : this.weapon;
    this.atk = { type, side, t: 0, dur: type === 'kick' ? KICK.dur : w ? WEAPONS[w].dur : FIST.dur, hit: this.remote, weapon: w };
    this.atkSeq = (this.atkSeq + 1) % 1000;
    this.game.onSwing(this);
  }

  _combat(dt) {
    if (this.inv > 0) this.inv -= dt;
    if (this.hitT > 0) this.hitT -= dt;
    if (this.regenT > 0) this.regenT -= dt; else if (this.isPlayer && this.state === 'ride') this.health = Math.min(this.maxHealth, this.health + dt * 3);
    const a = this.atk;
    if (!a) { this.atkCd -= dt; return; }
    a.t += dt;
    // a weapon is raised first and lands later in the swing than a jab
    if (!a.hit && a.t >= a.dur * (a.weapon ? 0.56 : 0.42)) { a.hit = true; this._resolve(a); }
    if (a.t >= a.dur) { this.atk = null; this.atkCd = this.isPlayer ? 0.06 : 0.9 + Math.random() * 1.3; }
  }

  _resolve(a) {
    const g = this.game, kick = a.type === 'kick', spec = kick ? KICK : a.weapon ? WEAPONS[a.weapon] : FIST;
    let best = null, bd = 1e9;
    for (const o of g.bikers) {
      if (o === this || o.state !== 'ride' || o.inv > 0 || o.out) continue;
      if (!this.human && !o.human) continue;
      const ds = o.s - this.s, dx = (o.x - this.x) * a.side;
      if (Math.abs(ds) < 1.8 && dx > 0.3 && dx < spec.reach) { const d = Math.abs(ds) + dx; if (d < bd) { bd = d; best = o; } }
    }
    if (!best) return;
    const dmg = spec.dmg * (this.isPlayer ? 1.25 : 0.8);
    g.strike(this, best, { dmg, side: a.side, push: spec.push, kick, weapon: a.weapon, lethal: !kick && !!a.weapon && WEAPONS[a.weapon].lethal });
  }

  // h: { dmg, side, push, kick, weapon, lethal }
  takeHit(h, by) {
    const dmg = h.dmg * (1 - this.armor);
    this.health -= dmg; this.pushVx += h.side * h.push; this.hitT = 0.25; this.regenT = 4; this.lastWeaponHit = h.weapon || null;
    if (!this.human) { this.engT = Math.max(this.engT, 2.5); this.engCd = 0; }
    this.game.onHit(by, this, dmg, h);
    if (this.health > 0) return;
    this.health = 0;
    if (h.lethal) this.dead = true;
    else if (h.weapon === 'bat') this.dazed = 1.8;              // a bat leaves you on the tarmac for a while
    this.crash(h.lethal ? 'dead' : 'ko', h.side * 3.2, by);
  }

  // ------------------------------------------------------------- crash
  crash(cause, kickX = 0, by = null) {
    if (this.state !== 'ride') return;
    const g = this.game, m = this.model;
    this.state = 'crash'; this.stT = 0; this.atk = null; this.nitroOn = false; this.airborne = false; this.crashes++;
    this.rollYaw = (kickX >= 0 ? 1 : -1) * (1.0 + Math.random() * 0.5);
    this.rs = this.s; this.rx = this.x; this.ry = 1.0 + this.air; this.rvs = this.v * 0.82; this.rvx = (this.vx + this.pushVx) * 0.5 + kickX;
    this.rvy = 3.5 + Math.min(6, this.v * 0.07); this.rang = 0; this.rspin = clamp(this.v * 0.2, 4, 13);
    this.bikeRollT = (kickX >= 0 ? -1 : 1) * 1.42; this.bikeSpin = (Math.random() - 0.5) * 3;
    this.vx = -kickX * 0.4; this.pushVx = 0; this.drift = 0;
    g.scene.add(m.rider); m.body.position.set(0, -1.0, 0); m.body.rotation.set(0, 0, 0); m.helmet.rotation.set(0, 0, 0); m.weapon.visible = false; m.patch.visible = false;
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
      if (this.dead) { this.state = 'dead'; this.stT = 0; }
      else if (this.stT > (this.isPlayer ? 0.5 : 0.9) + this.dazed) { this.state = 'run'; this.stT = 0; this.dazed = 0; }
    } else if (this.state === 'dead') {
      /* this rider's race is over: stay where they fell */
    } else if (this.state === 'run') {
      const ds = this.s - this.rs, dx = this.x - this.rx, d = Math.hypot(ds, dx), sp = Math.max(8.5, d / 1.5);
      if (d < 1.0 || this.stT > 4) { this.state = 'mount'; this.stT = 0; }
      else { this.rs += ds / d * sp * dt; this.rx += dx / d * sp * dt; this.runDir = ds >= 0 ? 1 : -1; this.runPhase += dt * 13; }
    } else if (this.state === 'mount') {
      if (this.stT > 0.38 && !this.remote) this._remount();      // a remote rider remounts when their phone says so
    }
  }

  _remount() {
    this.state = 'ride'; this.v = 0; this.vx = 0; this.pushVx = 0; this.lean = 0; this.yaw = 0; this.inv = 1.6; this.gvyPrev = 0;
    if (Math.abs(this.x) > RH - 0.7) this.x = Math.sign(this.x) * (RH - 0.9);
    this.health = Math.max(this.health, this.maxHealth * (this.isPlayer ? 0.6 : 0.5));
    this._attach();
    this.game.onRemount(this);
  }

  update(dt, inp, now) {
    if (this.out) return;
    if (this.remote) { this._remote(dt, now); this._combat(dt); return; }
    if (this.state === 'ride') {
      if (this.isPlayer && !this.finished && inp) this.ridePlayer(dt, inp); else this.rideAI(dt);
      this.integrate(dt);
    } else this._crashed(dt);
    this._combat(dt);
  }

  // --------------------------------------------------------- network
  // Compact record of this rider for the link.
  rec() {
    const a = this.atk;
    return [this.id, r2(this.s), r2(this.x), r2(this.v), r2(this.vx + this.pushVx), r2(this.lean), r2(this.air), STATES.indexOf(this.state), Math.round(this.health),
      WCODE.indexOf(this.weapon), this.atkSeq, a ? (a.type === 'kick' ? 2 : 1) * a.side : 0, this.crashes,
      (this.finished ? 1 : 0) | (this.out ? 2 : 0) | (this.dead ? 4 : 0) | (this.nitroOn ? 8 : 0) | (this.braking ? 16 : 0), this.finished ? r2(this.finishT) : 0];
  }

  // Take a record from the phone that owns this rider.
  applyNet(r, now) {
    const g = this.game, fl = r[13], st = r[7], w = WCODE[r[9]] || null;
    this.net = { t: now, s: r[1], x: r[2], v: r[3], vx: r[4], lean: r[5], air: r[6] };
    this.health = r[8]; this.nitroOn = !!(fl & 8); this.braking = !!(fl & 16); this.out = !!(fl & 2);
    if (w !== this.weapon) this.setWeapon(w);
    if (fl & 4) this.dead = true;
    if (st !== 0 && this.state === 'ride') { this.s = r[1]; this.x = r[2]; this.v = r[3]; this.crash(this.dead ? 'dead' : 'net', (Math.random() - 0.5) * 5); }
    else if (st === 0 && this.state !== 'ride' && this.stT > 0.25 && !this.dead) { this.s = r[1]; this.x = r[2]; this._remount(); }
    this.crashes = r[12];
    if (r[10] !== this.atkSeq) {
      this.atkSeq = r[10];
      if (r[11] && this.state === 'ride') { const k = Math.abs(r[11]) === 2; this.atk = null; this.attack(k ? 'kick' : 'punch', Math.sign(r[11])); this.atkSeq = r[10]; }
    }
    if ((fl & 1) && !this.finished) { this.finished = true; this.finishT = r[14]; g.onFinish(this); }
  }

  // Dead reckoning between records.
  _remote(dt, now) {
    const g = this.game, n = this.net;
    if (this.state !== 'ride') { this._crashed(dt); return; }
    if (!n) return;
    const age = clamp(now - n.t, 0, 0.5), ts = n.s + n.v * age, tx = n.x + n.vx * age, k = 1 - Math.exp(-9 * dt);
    this.sPrev = this.s; this.v = n.v; this.vx = n.vx;
    this.s += this.v * dt; this.x += this.vx * dt;
    if (Math.abs(ts - this.s) > 45) { this.s = ts; this.x = tx; } else { this.s += (ts - this.s) * k; this.x += (tx - this.x) * k; }
    this.s = clamp(this.s, 0, g.track.length - 30);
    g.track.sample(this.s, T);
    this.air = damp(this.air, n.air, 12, dt); this.y = g.groundY(T, this.x) + this.air;
    this.lean = damp(this.lean, n.lean, 10, dt); this.yaw = damp(this.yaw, Math.atan2(this.vx, Math.max(this.v, 8)), 10, dt); this.pitch = damp(this.pitch, 0, 8, dt);
    this.steerIn = clamp(this.vx / 6, -1, 1); this.accelNow = 0; this.drift = 0;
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
    { // tail lamp: dim running light, flaring when the brake is on (every rider, not just the player)
      m.brk = m.brk === undefined ? 0 : m.brk; m.brk += ((this.braking ? 1 : 0) - m.brk) * Math.min(1, dt * 18);
      const b = 0.3 + 0.7 * m.brk; m.tailMat.color.setRGB((m.night ? 5.5 : 2.4) * b + 0.35, 0.06 + 0.1 * m.brk, 0.03 + 0.03 * m.brk);
    }
    if (m.cop) {
      const on = Math.sin(time * 16) > 0, live = this.state === 'ride';
      m.cop.red.color.setRGB(on && live ? 9 : 0.3, 0, 0); m.cop.blue.color.setRGB(0, on || !live ? 0.02 : 0.6, on || !live ? 0.3 : 12);
      const k = live ? (m.night ? 0.5 : 0.16) : 0; m.cop.pool.color.setRGB(on ? k : 0, 0, on ? 0 : k * 1.3);
    }

    const set = (k, v) => { for (const mm of m.morphs) mm.morphTargetInfluences[MORPH[k]] = v; };
    for (const mm of m.morphs) mm.morphTargetInfluences.fill(0);
    if (riding) {
      const a = this.atk; let wP = 0, wR = 0, wK = 0, sg = -1, side = 'R';
      if (a) {
        const f = clamp(a.t / a.dur, 0, 1); sg = a.side > 0 ? -1 : 1; side = a.side > 0 ? 'R' : 'L';
        if (a.type === 'kick') wK = Math.pow(Math.sin(Math.PI * f), 0.6);
        else if (a.weapon) {        // raise, swing through, recover
          wR = f < 0.4 ? smoothstep(0, 0.4, f) : 1 - smoothstep(0.4, 0.58, f);
          wP = f < 0.4 ? 0 : f < 0.58 ? smoothstep(0.4, 0.58, f) : 1 - smoothstep(0.62, 1, f);
        } else wP = Math.pow(Math.sin(Math.PI * f), 0.6);
        set('punch' + side, wP); set('raise' + side, wR); set('kick' + side, wK);
      }
      // tuck in behind the screen at speed, sit up to brake or to fight
      const busy = Math.max(wP, wR, wK);
      this.tuckW = damp(this.tuckW || 0, clamp((this.v - 36) / 26, 0, 1) * (this.braking ? 0.2 : 1) * (1 - busy), 4, dt);
      const tk = this.tuckW; set('tuck', tk); setPatch(m, tk);
      // hang off the inside of the bike and keep the head level, like a racer through a bend
      const sway = Math.sin(time * 31 + this.id * 1.7) * 0.0025 * clamp(this.v / 20, 0.3, 1);
      m.body.position.set(-this.lean * 0.17, sway, clamp(-this.accelNow / 500, -0.03, 0.04));
      m.body.rotation.z = this.lean * 0.16 + (a && a.type !== 'kick' ? sg * 0.07 * wP : 0); m.body.rotation.x = clamp(-this.accelNow / 400, -0.03, 0.05);
      m.helmet.position.lerpVectors(HEAD_RIDE, HEAD_TUCK, tk); m.helmet.position.x += sg * 0.12 * wP;
      // the head looks where the fight is, or into the corner
      this.headYaw = damp(this.headYaw, a ? sg * 0.75 : -this.steerIn * 0.2 - this.lean * 0.25, a ? 14 : 5, dt);
      m.helmet.rotation.set(lerp(0.16, 0.05, tk), this.headYaw, -this.lean * 0.62);
      if (this.weapon) {
        const swinging = a && a.type !== 'kick' && a.weapon, hk = swinging ? sg : -1, p = swinging ? wP : 0, r = swinging ? wR : 0, rest = 1 - p - r;
        HAND_AT(hk, a && a.type !== 'kick' && hk === sg ? wP : 0, r, m.weapon.position);
        if (this.weapon === 'chain') _d.set(hk * (0.05 * rest + 0.15 * r + p), -rest + 0.55 * r - 0.12 * p, -0.2 * rest - 0.8 * r + 0.1 * p);
        else _d.set(hk * (0.22 * rest + 0.2 * r + 0.96 * p), 0.5 * rest + 0.95 * r + 0.03 * p, 0.84 * rest - 0.3 * r + 0.28 * p);
        m.weapon.quaternion.setFromUnitVectors(AY, _d.normalize());
      }
      return;
    }
    // rider is off the bike
    tr.sample(this.rs, T2);
    const ry = g.groundY(T2, this.rx), px = T2.x + T2.rx * this.rx, pz = T2.z + T2.rz * this.rx;
    _vz.set(T2.tx, T2.ty, T2.tz).normalize(); _vy.set(0, 1, 0); _vx.crossVectors(_vy, _vz).normalize(); _vz.crossVectors(_vx, _vy);
    let run = 0, flat = 0;
    if (this.state === 'crash' || this.state === 'down' || this.state === 'dead') {
      // thrown clear: the body flattens out, slides and rolls along its length
      const lying = this.state !== 'crash';
      flat = lying ? 1 : smoothstep(0, 0.22, this.stT);
      if (lying) this.rang = damp(this.rang, Math.round(this.rang / Math.PI) * Math.PI, 8, dt);
      m.rider.position.set(px, ry + (lying ? 0.17 : this.ry - 0.1), pz); m.body.position.set(0, -1.0, 0);
      _mat.makeBasis(_vx, _vy, _vz);
      m.rider.quaternion.setFromRotationMatrix(_mat).multiply(_q.setFromAxisAngle(AY, this.rollYaw * flat)).multiply(_q.setFromAxisAngle(AX, -Math.PI / 2 * flat)).multiply(_q.setFromAxisAngle(AY, this.rang));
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
    set('runA', wA); set('runB', wB); set('sprawl', flat);
    const up = Math.max(run, flat);
    m.helmet.position.lerpVectors(HEAD_RIDE, HEAD_RUN, up);
    m.helmet.rotation.set(0.16 * (1 - up), 0, 0);
  }

  dispose() { disposeBiker(this.model); }
}
