// Procedural route: the centre-line, the terrain it cuts through, and all
// roadside scenery. Everything is generated from the track seed.
import * as THREE from 'three';
import { clamp, lerp, smoothstep, mulberry32, Noise, blur1D } from './util.js';
import * as TX from './textures.js';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

export const STEP = 3;      // metres between centre-line samples
export const RH = 5.5;      // paved half-width
export const SH = 9.5;      // outer edge of the shoulder
export const ROWS = 100;    // samples per chunk (300 m)
export const START_S = 60;

const C3 = (hex) => { const c = new THREE.Color(hex); return [c.r, c.g, c.b]; };
const mix3 = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
const mul3 = (a, k) => [a[0] * k, a[1] * k, a[2] * k];

const BIOMES = {
  coast: { grass: C3('#76823f'), dry: C3('#a8935a'), rock: C3('#8a7862'), rock2: C3('#6f6050'), sand: C3('#d2bf96'), gravel: C3('#8c8474') },
  desert: { grass: C3('#c29a6a'), dry: C3('#cfab7c'), rock: C3('#a85f3c'), rock2: C3('#7d442e'), sand: C3('#d6b68a'), gravel: C3('#a59074') },
  forest: { grass: C3('#4b6631'), dry: C3('#666d3c'), rock: C3('#6c6862'), rock2: C3('#55524d'), sand: C3('#5a4936'), gravel: C3('#6c675d') },
  city: { grass: C3('#3c3e42'), dry: C3('#46484c'), rock: C3('#34363a'), rock2: C3('#2c2e31'), sand: C3('#3c3e42'), gravel: C3('#55575b') },
};

// ----------------------------------------------------------------- Track
export class Track {
  constructor(def) {
    this.def = def;
    this.noise = new Noise(def.seed + 101);
    this.pal = BIOMES[def.biome];
    this.finish = def.length;
    this._path();
    this._terrain();
  }

  baseHeight(x, z) {
    const d = this.def;
    return d.baseY + d.hillAmp * this.noise.fbm(x / d.hillLen, z / d.hillLen, 3);
  }

  _path() {
    const def = this.def, rnd = mulberry32(def.seed);
    const total = def.length + 700;
    const n = this.n = Math.floor(total / STEP) + 1;
    this.length = (n - 1) * STEP;
    const curv = this.curv = new Float32Array(n);
    let i = Math.floor(200 / STEP), heading = 0;
    const lastCurve = Math.floor((def.length - 260) / STEP);
    while (i < lastCurve) {
      i += Math.floor(lerp(def.straight[0], def.straight[1], rnd()) / STEP);
      const R = lerp(def.radius[0], def.radius[1], Math.pow(rnd(), 1.4));
      const ang = lerp(def.turn[0], def.turn[1], rnd());
      let dir = rnd() < 0.5 ? -1 : 1;
      if (Math.abs(heading + dir * ang) > def.maxHeading) dir = heading > 0 ? -1 : 1;
      const arc = ang * R, ease = Math.min(70, arc * 0.5), len = arc + ease, m = Math.ceil(len / STEP);
      if (i + m >= lastCurve) break;
      for (let k = 0; k < m; k++) {
        const t = k * STEP, w = Math.min(1, t / ease, (len - t) / ease), sw = w * w * (3 - 2 * w);
        curv[i + k] = dir * sw / R;
      }
      heading += dir * ang; i += m;
    }
    const px = new Float32Array(n), pz = new Float32Array(n);
    let x = 0, z = 0, h = 0;
    for (i = 0; i < n; i++) { px[i] = x; pz[i] = z; h += curv[i] * STEP; x += Math.sin(h) * STEP; z += Math.cos(h) * STEP; }
    const raw = new Float32Array(n);
    for (i = 0; i < n; i++) raw[i] = this.baseHeight(px[i], pz[i]);
    const py = blur1D(raw, Math.round(def.roadSmooth / STEP), 3);
    const P = this.pos = new Float32Array(n * 3), T = this.tan = new Float32Array(n * 3);
    const R = this.right = new Float32Array(n * 3), U = this.up = new Float32Array(n * 3);
    for (i = 0; i < n; i++) {
      const a = Math.max(0, i - 1), b = Math.min(n - 1, i + 1);
      let tx = px[b] - px[a], ty = py[b] - py[a], tz = pz[b] - pz[a];
      const tl = 1 / Math.hypot(tx, ty, tz); tx *= tl; ty *= tl; tz *= tl;
      let rx = -tz, rz = tx; const rl = 1 / Math.hypot(rx, rz); rx *= rl; rz *= rl;   // right = t x Y
      const ux = -rz * ty, uy = rz * tx - rx * tz, uz = rx * ty;                       // up = r x t
      const bk = clamp(curv[i] * def.bank, -0.075, 0.075), cb = Math.cos(bk), sb = Math.sin(bk);
      P[i * 3] = px[i]; P[i * 3 + 1] = py[i]; P[i * 3 + 2] = pz[i];
      T[i * 3] = tx; T[i * 3 + 1] = ty; T[i * 3 + 2] = tz;
      R[i * 3] = rx * cb + ux * sb; R[i * 3 + 1] = uy * sb; R[i * 3 + 2] = rz * cb + uz * sb;
      U[i * 3] = ux * cb - rx * sb; U[i * 3 + 1] = uy * cb; U[i * 3 + 2] = uz * cb - rz * sb;
    }
    // road X as a function of world Z (heading stays below 90 degrees, so Z is monotonic)
    const z0 = this.xz0 = pz[0] - 600, zN = pz[n - 1] + 600, m = Math.ceil((zN - z0) / 4) + 1;
    const xz = this.xz = new Float32Array(m);
    let k = 0;
    for (let j = 0; j < m; j++) {
      const zq = z0 + j * 4;
      while (k < n - 2 && pz[k + 1] < zq) k++;
      const t = clamp((zq - pz[k]) / (pz[k + 1] - pz[k] || 1), 0, 1);
      xz[j] = lerp(px[k], px[k + 1], t);
    }
  }

  roadXAt(z) {
    const f = clamp((z - this.xz0) / 4, 0, this.xz.length - 1.001), i = f | 0;
    return lerp(this.xz[i], this.xz[i + 1], f - i);
  }

  // Fills `o` with position, tangent, right, up and curvature at distance s.
  sample(s, o) {
    const f = clamp(s / STEP, 0, this.n - 1.001), i = f | 0, t = f - i, a = i * 3, b = a + 3;
    const P = this.pos, T = this.tan, R = this.right, U = this.up;
    o.x = P[a] + (P[b] - P[a]) * t; o.y = P[a + 1] + (P[b + 1] - P[a + 1]) * t; o.z = P[a + 2] + (P[b + 2] - P[a + 2]) * t;
    o.tx = T[a] + (T[b] - T[a]) * t; o.ty = T[a + 1] + (T[b + 1] - T[a + 1]) * t; o.tz = T[a + 2] + (T[b + 2] - T[a + 2]) * t;
    o.rx = R[a] + (R[b] - R[a]) * t; o.ry = R[a + 1] + (R[b + 1] - R[a + 1]) * t; o.rz = R[a + 2] + (R[b + 2] - R[a + 2]) * t;
    o.ux = U[a] + (U[b] - U[a]) * t; o.uy = U[a + 1] + (U[b + 1] - U[a + 1]) * t; o.uz = U[a + 2] + (U[b + 2] - U[a + 2]) * t;
    o.curv = this.curv[i] + (this.curv[i + 1] - this.curv[i]) * t;
    return o;
  }

  terrainH(x, z, dist, roadY) {
    const d = this.def, n = this.noise;
    let h = this.baseHeight(x, z);
    if (d.detailAmp) h += n.fbm(x / 38, z / 38, 3) * d.detailAmp * smoothstep(12, 60, dist);
    const m = d.mtn;
    if (m[2] > 0 || m[3] > 0) {
      const k = smoothstep(m[0], m[1], dist), f = n.fbm(x / 230 + 7.3, z / 230 - 2.1, 4);
      h += k * (m[2] + m[3] * (d.biome === 'desert' ? smoothstep(-0.12, 0.2, f) : 0.5 + 0.5 * f));
    }
    if (d.sea) h = lerp(h, -14, smoothstep(15, 78, x - this.roadXAt(z)));
    return lerp(roadY - 0.6, h, smoothstep(11, d.blendEnd, dist));
  }

  _terrain() {
    const n = this.n, P = this.pos, C = this.cell = 10, M = 470;
    let minX = 1e9, maxX = -1e9, minZ = 1e9, maxZ = -1e9;
    for (let i = 0; i < n; i++) { const x = P[i * 3], z = P[i * 3 + 2]; if (x < minX) minX = x; if (x > maxX) maxX = x; if (z < minZ) minZ = z; if (z > maxZ) maxZ = z; }
    const gx0 = this.gx0 = minX - M, gz0 = this.gz0 = minZ - M;
    const gw = this.gw = Math.ceil((maxX - minX + 2 * M) / C) + 1, gh = this.gh = Math.ceil((maxZ - minZ + 2 * M) / C) + 1;
    const D = this.D = new Float32Array(gw * gh).fill(1e12), I = new Int32Array(gw * gh).fill(-1);
    const stamp = (i, rad) => {
      const x = P[i * 3], z = P[i * 3 + 2], rc = Math.ceil(rad / C);
      const cx = Math.round((x - gx0) / C), cz = Math.round((z - gz0) / C);
      const x0 = Math.max(0, cx - rc), x1 = Math.min(gw - 1, cx + rc), z0 = Math.max(0, cz - rc), z1 = Math.min(gh - 1, cz + rc);
      for (let gz = z0; gz <= z1; gz++) {
        const dz = gz * C + gz0 - z, dz2 = dz * dz; let k = gz * gw + x0;
        for (let gx = x0; gx <= x1; gx++, k++) { const dx = gx * C + gx0 - x, d2 = dx * dx + dz2; if (d2 < D[k]) { D[k] = d2; I[k] = i; } }
      }
    };
    for (let i = 0; i < n; i += 3) stamp(i, 460);
    for (let i = 0; i < n; i++) stamp(i, 70);
    const H = this.H = new Float32Array(gw * gh);
    for (let gz = 0, k = 0; gz < gh; gz++) for (let gx = 0; gx < gw; gx++, k++) {
      const x = gx * C + gx0, z = gz * C + gz0, i = I[k];
      if (i < 0) { D[k] = 470; H[k] = this.terrainH(x, z, 470, 0); continue; }
      const dist = Math.sqrt(D[k]); D[k] = dist;
      H[k] = this.terrainH(x, z, dist, P[i * 3 + 1]);
    }
  }

  // Terrain height (R) and distance to the road (G) for shaders that plant things on the ground.
  heightTexture() {
    const n = this.gw * this.gh, d = new Float32Array(n * 2);
    for (let i = 0; i < n; i++) { d[i * 2] = this.H[i]; d[i * 2 + 1] = this.D[i]; }
    const t = new THREE.DataTexture(d, this.gw, this.gh, THREE.RGFormat, THREE.FloatType);
    t.minFilter = t.magFilter = THREE.NearestFilter; t.needsUpdate = true;
    return t;
  }

  heightAt(x, z) {
    const C = this.cell, fx = clamp((x - this.gx0) / C, 0, this.gw - 1.001), fz = clamp((z - this.gz0) / C, 0, this.gh - 1.001);
    const ix = fx | 0, iz = fz | 0, tx = fx - ix, tz = fz - iz, H = this.H, k = iz * this.gw + ix;
    return lerp(lerp(H[k], H[k + 1], tx), lerp(H[k + this.gw], H[k + this.gw + 1], tx), tz);
  }

  roadDist(x, z) {
    const C = this.cell, ix = clamp(Math.round((x - this.gx0) / C), 0, this.gw - 1), iz = clamp(Math.round((z - this.gz0) / C), 0, this.gh - 1);
    return this.D[iz * this.gw + ix];
  }

  terrainColor(x, z, y, ny, dist) {
    const B = this.pal, n = this.noise, biome = this.def.biome;
    const n1 = n.fbm(x / 90, z / 90, 2) * 0.5 + 0.5, n2 = n.n2(x / 17, z / 17) * 0.5 + 0.5;
    let c = mix3(B.grass, B.dry, smoothstep(0.32, 0.72, n1));
    c = mul3(c, 0.82 + 0.34 * n2);
    let rock = smoothstep(0.88, 0.66, ny);
    if (biome === 'desert') rock = Math.max(rock, smoothstep(0.93, 0.8, ny));
    if (rock > 0) {
      const band = 0.5 + 0.5 * Math.sin(y * 0.6 + n1 * 4);
      c = mix3(c, mul3(mix3(B.rock, B.rock2, band), 0.85 + 0.3 * n2), rock);
    }
    if (biome === 'coast') c = mix3(c, mul3(B.sand, y < 0.8 ? 0.7 : 1), smoothstep(5, 1.6, y));
    return c;
  }
}

// ----------------------------------------------------------------- Batches
class Batch {
  constructor() { this.p = []; this.n = []; this.c = []; this.u = []; this.idx = []; this.count = 0; }
  v(x, y, z, nx, ny, nz, col, u = 0, v = 0) {
    this.p.push(x, y, z); this.n.push(nx, ny, nz); this.c.push(col[0], col[1], col[2]); this.u.push(u, v);
    return this.count++;
  }
  quad(a, b, c, d) { this.idx.push(a, b, c, a, c, d); }
  // Parallelogram: centre C, normal N, half-vectors U and V with U x V = N.
  face(C, N, U, V, col, uv) {
    const a = this.v(C[0] - U[0] - V[0], C[1] - U[1] - V[1], C[2] - U[2] - V[2], N[0], N[1], N[2], col, uv ? uv[0] : 0, uv ? uv[1] : 0);
    const b = this.v(C[0] + U[0] - V[0], C[1] + U[1] - V[1], C[2] + U[2] - V[2], N[0], N[1], N[2], col, uv ? uv[2] : 0, uv ? uv[1] : 0);
    const c = this.v(C[0] + U[0] + V[0], C[1] + U[1] + V[1], C[2] + U[2] + V[2], N[0], N[1], N[2], col, uv ? uv[2] : 0, uv ? uv[3] : 0);
    const d = this.v(C[0] - U[0] + V[0], C[1] - U[1] + V[1], C[2] - U[2] + V[2], N[0], N[1], N[2], col, uv ? uv[0] : 0, uv ? uv[3] : 0);
    this.quad(a, b, c, d);
  }
  // Flat soft contact-shadow quad on the ground: half-sizes (rx along (ax,az), rz across), lifted a hair above the surface.
  ao(x, y, z, ax, az, rx, rz) {
    this.face([x, y + 0.05, z], [0, 1, 0], [-az * rz, 0, ax * rz], [ax * rx, 0, az * rx], [1, 1, 1], [0, 0, 1, 1]);
  }
  // Upright box whose local X axis is the horizontal unit vector (ax, az).
  box(cx, cy, cz, ax, az, sx, sy, sz, col, noBottom = true) {
    const X = [ax, 0, az], Y = [0, 1, 0], Z = [-az, 0, ax];
    const hx = mul3(X, sx / 2), hy = mul3(Y, sy / 2), hz = mul3(Z, sz / 2), C = [cx, cy, cz];
    const off = (v, s) => [C[0] + v[0] * s, C[1] + v[1] * s, C[2] + v[2] * s], neg = (v) => [-v[0], -v[1], -v[2]];
    this.face(off(hx, 1), X, hy, hz, col); this.face(off(hx, -1), neg(X), hz, hy, col);
    this.face(off(hy, 1), Y, hz, hx, col); if (!noBottom) this.face(off(hy, -1), neg(Y), hx, hz, col);
    this.face(off(hz, 1), Z, hx, hy, col); this.face(off(hz, -1), neg(Z), hy, hx, col);
  }
  // Open tapered cylinder standing on (x, y, z).
  cyl(x, y, z, r0, r1, h, col, seg = 6) {
    const base = this.count;
    for (let k = 0; k <= seg; k++) {
      const a = k / seg * 6.2831853, c = Math.cos(a), sn = Math.sin(a);
      this.v(x + c * r0, y, z + sn * r0, c, 0.1, sn, col); this.v(x + c * r1, y + h, z + sn * r1, c, 0.1, sn, col);
    }
    for (let k = 0; k < seg; k++) { const b = base + k * 2; this.quad(b + 2, b, b + 1, b + 3); }
  }
  geometry(m, col, mat4) {
    const pos = m.attributes.position, nor = m.attributes.normal, base = this.count, v = new THREE.Vector3(), nm = new THREE.Matrix3().getNormalMatrix(mat4);
    for (let i = 0; i < pos.count; i++) {
      v.fromBufferAttribute(pos, i).applyMatrix4(mat4); const x = v.x, y = v.y, z = v.z;
      v.fromBufferAttribute(nor, i).applyMatrix3(nm).normalize();
      this.v(x, y, z, v.x, v.y, v.z, col);
    }
    if (m.index) for (let i = 0; i < m.index.count; i++) this.idx.push(base + m.index.getX(i));
    else for (let i = 0; i < pos.count; i++) this.idx.push(base + i);
  }
  build(material, shadow) {
    if (!this.count) return null;
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.c, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(this.u, 2));
    if (this.sway) g.setAttribute('aSway', new THREE.Float32BufferAttribute(this.sway, 1));
    g.setIndex(this.idx);
    const m = new THREE.Mesh(g, material);
    m.castShadow = !!(shadow & 1); m.receiveShadow = !!(shadow & 2);
    return m;
  }
}

class VegBatch extends Batch {
  constructor() { super(); this.sway = []; }
  // Upright card set (2 or 3 crossed planes). `fixed` gives every vertex the same sway value (used for the crowd).
  addUV(x, y, z, w, h, uv, tint, rot, planes = 2, fixed = 0) {
    const [u0, v0, u1, v1] = uv;
    for (let k = 0; k < planes; k++) {
      const a = rot + k * Math.PI / planes, dx = Math.cos(a) * w / 2, dz = Math.sin(a) * w / 2;
      const nx = Math.cos(a) * 0.75, nz = Math.sin(a) * 0.75;
      const i0 = this.v(x - dx, y, z - dz, -nx, 0.55, -nz, tint, u0, v0), i1 = this.v(x + dx, y, z + dz, nx, 0.55, nz, tint, u1, v0);
      const i2 = this.v(x + dx, y + h, z + dz, nx * 0.7, 0.9, nz * 0.7, tint, u1, v1), i3 = this.v(x - dx, y + h, z - dz, -nx * 0.7, 0.9, -nz * 0.7, tint, u0, v1);
      if (fixed) this.sway.push(fixed, fixed, fixed, fixed); else this.sway.push(0, 0, h * 0.012, h * 0.012);
      this.idx.push(i0, i1, i2, i0, i2, i3, i0, i2, i1, i0, i3, i2);
    }
  }
  add(x, y, z, w, h, cell, tint, rot, planes = 2) {
    const q = TX.VEG_CELLS[cell];
    this.addUV(x, y, z, w, h, [(q.x + 4) / 1024, 1 - (q.y + q.h - 4) / 1024, (q.x + q.w - 4) / 1024, 1 - (q.y + 4) / 1024], tint, rot, planes);
  }
}

// ------------------------------------------------------------------ World
export class World {
  constructor(track, opts) {
    this.track = track; this.def = track.def; this.opts = opts;
    this.group = new THREE.Group();
    this.rnd = mulberry32(track.def.seed * 3 + 5);
    this.obst = [];
    this.walls = { L: null, R: null };
    this.disposables = [];
    this.timeU = opts.timeU; this.q = opts.q || {};
    // stretches of road lined with barriers, sponsor boards and spectators
    const L = track.finish;
    this.zones = [[START_S - 40, START_S + 250], [L - 260, L + 80], [L * 0.38 - 90, L * 0.38 + 90], [L * 0.69 - 90, L * 0.69 + 90]];
    this.startLights = [];
    this._materials();
    this._tiles();
    this.chunks = []; this._ao = [];
    const nChunks = Math.ceil((track.n - 1) / ROWS);
    for (let c = 0; c < nChunks; c++) this.chunks.push(this._chunk(c));
    // contact-shadow blobs: one mesh per few chunks instead of one per chunk, so the extra cost is a couple of draw calls
    this.aoMeshes = [];
    for (const a of this._ao) if (a && a.b.count) { const m = a.b.build(this.mat.ao, 0); m.renderOrder = 1; m.geometry.computeBoundingSphere(); this.group.add(m); this.aoMeshes.push({ m, s0: a.s0, s1: a.s1 }); }
    if (this.def.sea) this._water();
    if (this.def.city) this.walls.L = this.walls.R = RH;
    if (this.def.guard === 'L') this.walls.L = RH + 1.35;
    if (this.def.guard === 'R') this.walls.R = RH + 1.35;
  }

  _own(x) { this.disposables.push(x); return x; }
  _aoFor(ci) {
    const k = (ci / 4) | 0;
    if (!this._ao[k]) this._ao[k] = { b: new Batch(), s0: ci * ROWS * STEP, s1: 0 };
    this._ao[k].s1 = Math.max(this._ao[k].s1, (ci + 1) * ROWS * STEP);
    return this._ao[k].b;
  }
  inZone(s) { for (const z of this.zones) if (s >= z[0] && s < z[1]) return true; return false; }

  _materials() {
    const d = this.def, own = (x) => this._own(x), M = this.mat = {};
    // asphalt: colour + roughness on every tier; the baked height-derived normal map only on High/Ultra,
    // where Low/Medium keep the cheap tiled grain normal
    const hiQ = (this.q.road || 1024) >= 2048, pal0 = this.track.pal;
    const set = TX.asphaltSet(d.seed, d.wet, this.q.road || 1024, { normal: hiQ, rough: hiQ ? 1024 : 512, edge: pal0.gravel });
    own(set.map); own(set.rough);
    let nrm = set.normal; if (nrm) own(nrm); else { nrm = own(TX.grainNormal(256, 3, 2.2, 1)); nrm.repeat.set(6, 14); }
    M.road = own(new THREE.MeshStandardMaterial({ map: set.map, roughnessMap: set.rough, normalMap: nrm, normalScale: new THREE.Vector2(0.9, 0.9), roughness: 1, metalness: 0 }));
    if (d.wet) { M.road.envMapIntensity = 1.8; M.road.normalScale.set(hiQ ? 0.55 : 0.2, hiQ ? 0.55 : 0.2); }
    // roughness map: R = dry, G = wet (water film in the ruts, mirror puddles). The wetness uniform follows the rain squalls.
    this.wetU = { value: d.wet ? 0.85 : 0 };
    M.road.onBeforeCompile = (sh) => {
      sh.uniforms.uWet = this.wetU;
      sh.fragmentShader = 'uniform float uWet;\n' + sh.fragmentShader.replace('#include <roughnessmap_fragment>',
        `float roughnessFactor = roughness;
         vec4 texelRoughness = texture2D(roughnessMap, vRoughnessMapUv);
         roughnessFactor = mix(texelRoughness.r, texelRoughness.g, uWet);`);
    };
    const kind = d.biome === 'forest' || d.biome === 'coast' ? 'grass' : d.biome === 'desert' ? 'sand' : 'concrete';
    const gd = own(TX.groundDetail(kind, d.seed + 9)), gn = own(TX.grainNormal(256, 11, 1.6, 2));
    gn.repeat.set(3, 3);
    M.ground = own(new THREE.MeshStandardMaterial({ map: gd, normalMap: gn, normalScale: new THREE.Vector2(0.8, 0.8), vertexColors: true, roughness: d.wet ? 0.5 : 0.97, metalness: 0 }));
    // break up texture tiling by modulating the detail map with itself at two coarser scales
    M.ground.onBeforeCompile = (sh) => {
      sh.fragmentShader = sh.fragmentShader.replace('#include <map_fragment>', `
        #ifdef USE_MAP
          vec3 gA = texture2D(map, vMapUv).rgb;
          float gB = texture2D(map, vMapUv * 0.137 + 0.31).g;
          float gC = texture2D(map, vMapUv * 0.029 + 0.67).g;
          diffuseColor.rgb *= gA * (0.5 + 0.85 * gB) * (0.6 + 0.66 * gC) * 1.3;
        #endif`);
    };
    M.misc = own(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.85, metalness: 0.05 }));
    M.metal = own(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.42, metalness: 0.85 }));
    const atlas = own(TX.vegetationAtlas(d.biome, d.seed + 17, this.q.atlas || 1024));
    M.veg = own(new THREE.MeshStandardMaterial({ map: atlas, alphaTest: 0.42, vertexColors: true, roughness: 1, metalness: 0 }));
    const tu = this.timeU;
    M.veg.onBeforeCompile = (sh) => {
      sh.uniforms.uTime = tu;
      sh.vertexShader = 'uniform float uTime;\nattribute float aSway;\n' + sh.vertexShader.replace('#include <begin_vertex>',
        `#include <begin_vertex>
         float swA = uTime * 1.6 + position.x * 0.31 + position.z * 0.23;
         transformed.x += sin(swA) * aSway; transformed.z += cos(swA * 0.8) * aSway * 0.7;`);
    };
    M.vegDepth = own(new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking, map: atlas, alphaTest: 0.42 }));
    M.sign = own(new THREE.MeshStandardMaterial({ map: own(TX.signAtlas()), roughness: 0.6, metalness: 0.1 }));
    if (d.night) { M.sign.emissive = new THREE.Color(0.25, 0.25, 0.25); M.sign.emissiveMap = M.sign.map; }
    M.emissive = own(new THREE.MeshBasicMaterial({ vertexColors: true }));
    M.decal = own(new THREE.MeshStandardMaterial({ map: M.sign.map, roughness: 0.82, metalness: 0, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }));
    // soft ambient-occlusion blobs under trees, bales and stands (one extra batch per chunk, no lights, no shadow maps)
    M.ao = own(new THREE.MeshBasicMaterial({ map: own(TX.blobShadow()), color: 0x000000, transparent: true, opacity: d.wet ? 0.5 : 0.62, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 }));
    M.paint = own(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.78, metalness: 0, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }));
    M.banner = own(new THREE.MeshStandardMaterial({ map: own(TX.bannerAtlas()), roughness: 0.7, metalness: 0 }));
    if (d.night) { M.banner.emissive = new THREE.Color(0.18, 0.18, 0.18); M.banner.emissiveMap = M.banner.map; }
    const crowdTex = own(TX.crowdAtlas(d.seed + 41));
    M.crowd = own(new THREE.MeshStandardMaterial({ map: crowdTex, alphaTest: 0.5, vertexColors: true, roughness: 1, metalness: 0 }));
    M.crowd.onBeforeCompile = (sh) => {
      sh.uniforms.uTime = this.timeU;   // spectators bounce on the spot, each on their own beat
      sh.vertexShader = 'uniform float uTime;\nattribute float aSway;\n' + sh.vertexShader.replace('#include <begin_vertex>',
        `#include <begin_vertex>
         transformed.y += max(0.0, sin(uTime * 6.5 + aSway * 40.0)) * 0.085 * step(1.5, aSway);`);
    };
    M.crowdDepth = own(new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking, map: crowdTex, alphaTest: 0.5 }));
    M.glow = own(new THREE.MeshBasicMaterial({ map: own(TX.glowTexture()), vertexColors: true, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, fog: false, side: THREE.DoubleSide, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }));
    M.wire = own(new THREE.LineBasicMaterial({ color: 0x0c0c0c }));
    if (d.city) {
      M.bld = [0, 1].map((s) => {
        const f = TX.facade(d.seed + s * 13, s); own(f.map); own(f.emissive);
        return own(new THREE.MeshStandardMaterial({ map: f.map, emissiveMap: f.emissive, emissive: 0xffffff, emissiveIntensity: 0.95, vertexColors: true, roughness: s ? 0.3 : 0.7, metalness: s ? 0.5 : 0.05 }));
      });
      M.neon = own(new THREE.MeshBasicMaterial({ map: own(TX.neonAtlas()) }));
      M.neon.color.setRGB(1.7, 1.7, 1.7);
    }
  }

  // Terrain is a world-space height grid cut into 200 m tiles near the road.
  _tiles() {
    const t = this.track, C = t.cell, TS = 20, gw = t.gw, gh = t.gh, H = t.H, D = t.D;
    const hAt = (ix, iz) => H[clamp(iz, 0, gh - 1) * gw + clamp(ix, 0, gw - 1)];
    const limit = this.def.city ? 120 : 330;
    for (let tz = 0; tz + TS < gh; tz += TS) for (let tx = 0; tx + TS < gw; tx += TS) {
      let near = 1e9;
      for (let a = 0; a <= 2; a++) for (let b = 0; b <= 2; b++) near = Math.min(near, D[(tz + a * TS / 2) * gw + tx + b * TS / 2]);
      if (near > limit) continue;
      const N = TS + 1, pos = new Float32Array(N * N * 3), nor = new Float32Array(N * N * 3), col = new Float32Array(N * N * 3), uv = new Float32Array(N * N * 2);
      for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
        const ix = tx + i, iz = tz + j, k = j * N + i, x = ix * C + t.gx0, z = iz * C + t.gz0, y = hAt(ix, iz);
        let nx = hAt(ix - 1, iz) - hAt(ix + 1, iz), nz = hAt(ix, iz - 1) - hAt(ix, iz + 1), ny = 2 * C;
        const il = 1 / Math.hypot(nx, ny, nz); nx *= il; ny *= il; nz *= il;
        pos[k * 3] = x; pos[k * 3 + 1] = y; pos[k * 3 + 2] = z;
        nor[k * 3] = nx; nor[k * 3 + 1] = ny; nor[k * 3 + 2] = nz;
        const c = t.terrainColor(x, z, y, ny, D[clamp(iz, 0, gh - 1) * gw + clamp(ix, 0, gw - 1)]);
        col[k * 3] = c[0]; col[k * 3 + 1] = c[1]; col[k * 3 + 2] = c[2];
        uv[k * 2] = x / 9; uv[k * 2 + 1] = z / 9;
      }
      const idx = [];
      for (let j = 0; j < TS; j++) for (let i = 0; i < TS; i++) { const a = j * N + i, b = a + 1, c = a + N, d = c + 1; idx.push(a, c, b, b, c, d); }
      const g = new THREE.BufferGeometry();
      g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
      g.setAttribute('color', new THREE.BufferAttribute(col, 3)); g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
      g.setIndex(idx);
      const m = new THREE.Mesh(g, this.mat.ground); m.receiveShadow = true;
      this.group.add(m);
    }
  }

  _water() {
    const nm = this._own(TX.waterNormal()); nm.repeat.set(900, 900);
    const mat = this._own(new THREE.MeshStandardMaterial({ color: 0x0a3a4c, roughness: 0.12, metalness: 0.15, normalMap: nm, normalScale: new THREE.Vector2(0.55, 0.55), envMapIntensity: 1.25 }));
    const g = new THREE.PlaneGeometry(16200, 16200); g.rotateX(-Math.PI / 2);
    this.water = new THREE.Mesh(g, mat); this.water.position.y = 0;
    this.waterNormal = nm; this.group.add(this.water);
  }

  addObstacle(s, x, r) { const b = (s / 30) | 0; (this.obst[b] || (this.obst[b] = [])).push({ s, x, r }); }

  _chunk(ci) {
    const t = this.track, def = this.def, r = this.rnd, pal = t.pal, P = t.pos, R = t.right, T = t.tan, U = t.up;
    const i0 = ci * ROWS, i1 = Math.min(t.n - 1, i0 + ROWS), grp = new THREE.Group();
    const road = new Batch(), sh = new Batch(), misc = new Batch(), metal = new Batch(), veg = new VegBatch(), sign = new Batch();
    const em = new Batch(), glow = new Batch(), bld = [new Batch(), new Batch()], neon = new Batch(), wires = [];
    const crowd = new VegBatch(), banner = new Batch(), decal = new Batch(), paint = new Batch(), ao = this._aoFor(ci);
    const WHITE = [1, 1, 1];
    let zone = false;
    // world point on row i at lateral offset x (track right = +x), on the banked road plane
    const pt = (i, x) => [P[i * 3] + R[i * 3] * x, P[i * 3 + 1] + R[i * 3 + 1] * x, P[i * 3 + 2] + R[i * 3 + 2] * x];
    const hr = (i) => { const x = -T[i * 3 + 2], z = T[i * 3], l = Math.hypot(x, z); return [x / l, z / l]; };   // horizontal right
    const gpt = (i, x) => { const h = hr(i), X = P[i * 3] + h[0] * x, Z = P[i * 3 + 2] + h[1] * x; return [X, t.heightAt(X, Z), Z]; };

    // --- pavement, shoulders, kerbs
    const gravel = pal.gravel, side = def.city;
    for (let i = i0; i <= i1; i++) {
      const u = [U[i * 3], U[i * 3 + 1], U[i * 3 + 2]], a = pt(i, -RH), b = pt(i, RH), v = i * STEP / 24;
      road.v(a[0], a[1], a[2], u[0], u[1], u[2], WHITE, 0, v); road.v(b[0], b[1], b[2], u[0], u[1], u[2], WHITE, 1, v);
      for (const sgn of [-1, 1]) {
        const e = sgn < 0 ? a : b;
        if (side) {
          const h = hr(i), o = [e[0] + h[0] * sgn * 7.2, e[1] + 0.16, e[2] + h[1] * sgn * 7.2];
          const k1 = mul3(pal.gravel, 1.25), k2 = mul3(pal.gravel, 0.95);
          sh.v(e[0], e[1], e[2], -h[0] * sgn, 0, -h[1] * sgn, k1, e[0] / 9, e[2] / 9);
          sh.v(e[0], e[1] + 0.16, e[2], -h[0] * sgn, 0.3, -h[1] * sgn, k1, e[0] / 9, e[2] / 9);
          sh.v(e[0], e[1] + 0.16, e[2], 0, 1, 0, k2, e[0] / 4, e[2] / 4);
          sh.v(o[0], o[1], o[2], 0, 1, 0, k2, o[0] / 4, o[2] / 4);
        } else {
          // road edge -> scuffed gravel -> terrain, so the asphalt does not end in a straight seam
          const o = gpt(i, sgn * SH), tc = t.terrainColor(o[0], o[2], o[1], 1, SH), md = [e[0] + (o[0] - e[0]) * 0.42, e[1] + (o[1] - e[1]) * 0.42 - 0.03, e[2] + (o[2] - e[2]) * 0.42];
          const jt = 0.88 + (((i * 7919) % 13) / 13) * 0.2;
          sh.v(e[0], e[1] - 0.01, e[2], u[0], u[1], u[2], mul3(gravel, 1.12), e[0] / 9, e[2] / 9);
          sh.v(md[0], md[1], md[2], 0, 1, 0, mix3(mul3(gravel, 0.8 * jt), tc, 0.3), md[0] / 7, md[2] / 7);
          sh.v(o[0], o[1] - 0.04, o[2], 0, 1, 0, mix3(gravel, tc, 0.85), o[0] / 9, o[2] / 9);
        }
      }
    }
    const per = side ? 8 : 6;
    for (let k = 0; k < i1 - i0; k++) {
      const a = k * 2; road.idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
      const q = k * per, n = q + per;
      if (side) {
        // left side verts: 0 road-edge, 1 kerb-top, 2 walk-in, 3 walk-out ; right side: 4..7
        sh.idx.push(q + 1, q, n, q + 1, n, n + 1, q + 3, q + 2, n + 2, q + 3, n + 2, n + 3);
        sh.idx.push(q + 4, q + 5, n + 4, q + 5, n + 5, n + 4, q + 6, q + 7, n + 6, q + 7, n + 7, n + 6);
      } else {
        // left e,m,o = q..q+2 ; right e,m,o = q+3..q+5
        sh.idx.push(q + 1, q, n, q + 1, n, n + 1, q + 2, q + 1, n + 1, q + 2, n + 1, n + 2);
        sh.idx.push(q + 3, q + 4, n + 3, q + 4, n + 4, n + 3, q + 4, q + 5, n + 4, q + 5, n + 5, n + 4);
      }
    }

    // --- guard rail
    const rail = (sgn) => {
      const xr = sgn * (RH + 1.35), steel = [0.62, 0.65, 0.67];
      for (let i = i0; i < i1; i++) {
        const a = pt(i, xr), b = pt(i + 1, xr), h = hr(i), nx = -h[0] * sgn, nz = -h[1] * sgn;
        for (const [y0, y1, n] of [[0.42, 0.78, 1], [0.42, 0.78, -1]]) {
          const o = n < 0 ? 0.06 : 0, ox = -nx * o, oz = -nz * o;
          const v0 = metal.v(a[0] + ox, a[1] + y0, a[2] + oz, nx * n, 0, nz * n, steel), v1 = metal.v(b[0] + ox, b[1] + y0, b[2] + oz, nx * n, 0, nz * n, steel);
          const v2 = metal.v(b[0] + ox, b[1] + y1, b[2] + oz, nx * n, 0.2, nz * n, steel), v3 = metal.v(a[0] + ox, a[1] + y1, a[2] + oz, nx * n, 0.2, nz * n, steel);
          if ((n > 0) !== (sgn > 0)) metal.quad(v0, v1, v2, v3); else metal.quad(v1, v0, v3, v2);
        }
        if (i % 2 === 0) misc.box(a[0] - nx * 0.1, a[1] + 0.3, a[2] - nz * 0.1, h[0], h[1], 0.1, 0.95, 0.12, [0.3, 0.31, 0.32]);
      }
    };
    if (def.guard === 'L') rail(-1); if (def.guard === 'R') rail(1);

    // --- scenery, row by row
    const BARK = [0.15, 0.105, 0.075];
    const veget = (i, sgn, dmin, dmax, cells, hRange, aspect, pw, obstacle, trunk = 0) => {
      if (zone && dmin < 17) dmin = 17;
      const d = dmin + (dmax - dmin) * Math.pow(r(), pw), h2 = hr(i), jit = (r() - 0.5) * STEP;
      const X = P[i * 3] + h2[0] * d * sgn + T[i * 3] * jit, Z = P[i * 3 + 2] + h2[1] * d * sgn + T[i * 3 + 2] * jit;
      if (t.roadDist(X, Z) < dmin - 4) return;
      const y = t.heightAt(X, Z);
      if (def.sea && y < 2.2) return;
      const cell = cells[(r() * cells.length) | 0], h = lerp(hRange[0], hRange[1], r()), k = 0.72 + r() * 0.38;
      veg.add(X, y - 0.12, Z, h * aspect, h, cell, [k, k * (0.94 + r() * 0.1), k * 0.95], r() * 3.14, trunk && d < 80 ? 3 : 2);
      // a real trunk for trees close to the road, so they hold up as you pass
      if (trunk && d < 60) { const tr = h * 0.013 * (0.8 + r() * 0.5); ao.ao(X, y - 0.08, Z, h2[0], h2[1], h * 0.2, h * 0.2); misc.cyl(X, y - 0.4, Z, tr * 1.25, tr * 0.7, h * trunk + 0.4, mul3(BARK, 0.8 + r() * 0.5)); }
      if (obstacle && d < 20) this.addObstacle(i * STEP + jit, d * sgn, obstacle);
    };
    const rockGeo = World.rocks();
    const rock = (i, sgn, dmin, dmax, sMin, sMax) => {
      const d = dmin + (dmax - dmin) * Math.pow(r(), 1.5), h2 = hr(i);
      const X = P[i * 3] + h2[0] * d * sgn, Z = P[i * 3 + 2] + h2[1] * d * sgn;
      if (t.roadDist(X, Z) < dmin - 3) return;
      const y = t.heightAt(X, Z); if (def.sea && y < 0.5) return;
      const s = lerp(sMin, sMax, Math.pow(r(), 2)), k = 0.7 + r() * 0.4;
      const m = new THREE.Matrix4().compose(new THREE.Vector3(X, y - s * 0.25, Z), new THREE.Quaternion().setFromEuler(new THREE.Euler(r() * 0.5, r() * 6.3, r() * 0.5)), new THREE.Vector3(s * (0.8 + r() * 0.6), s * (0.6 + r() * 0.5), s * (0.8 + r() * 0.6)));
      misc.geometry(rockGeo[(r() * rockGeo.length) | 0], mul3(mix3(pal.rock, pal.rock2, r()), k), m);
      if (d < 18) this.addObstacle(i * STEP, d * sgn, s * 0.7);
    };

    for (let i = i0; i < i1; i++) {
      const s = i * STEP, kappa = t.curv[i], h2 = hr(i);
      const seaSide = def.sea ? -1 : 0;
      zone = this.inZone(s);
      this._raceRow(i, zone, { misc, metal, sign, crowd, banner, paint, ao, wires, pt, gpt, hr });
      for (const sgn of [-1, 1]) {
        if (def.biome === 'forest') {
          if (r() < 0.95) veget(i, sgn, 11, 150, [0, 1, 2, 3], [11, 20], 0.5, 2.0, 0.4, 0.42);
          if (r() < 0.55) veget(i, sgn, 11, 90, [0, 1, 2, 3], [9, 17], 0.5, 1.3, 0.4, 0.42);
          if (r() < 0.3) veget(i, sgn, 12, 80, [4, 5, 6], [6, 10], 1, 1.4, 0.4, 0.36);
          if (r() < 0.55) veget(i, sgn, 8.5, 40, [8, 9, 7], [1.3, 3.2], 1, 1.6, 0);
          if (r() < 0.9) veget(i, sgn, 6.6, 22, [10, 11], [0.5, 1.2], 1.4, 1.2, 0);
          if (r() < 0.03) rock(i, sgn, 10, 60, 0.6, 2.6);
        } else if (def.biome === 'coast') {
          if (sgn === seaSide) {
            if (r() < 0.35) veget(i, sgn, 7.6, 14, [10, 11], [0.4, 1.0], 1.4, 1, 0);
            if (r() < 0.06) veget(i, sgn, 8.2, 14, [6, 7, 9], [0.9, 1.8], 1, 1, 0);
          } else {
            if (r() < 0.14) veget(i, sgn, 11, 90, [0, 1, 2], [9, 15], 0.5, 1.5, 0.35);
            if (r() < 0.1) veget(i, sgn, 14, 130, [3], [8, 14], 0.5, 1.2, 0.4, 0.42);
            if (r() < 0.16) veget(i, sgn, 13, 140, [4, 5], [5, 9], 1, 1.2, 0.4, 0.36);
            if (r() < 0.6) veget(i, sgn, 8.5, 80, [6, 7, 8, 9], [1.2, 3.4], 1, 1.5, 0);
            if (r() < 0.95) veget(i, sgn, 6.6, 30, [10, 11], [0.5, 1.3], 1.4, 1.3, 0);
            if (r() < 0.04) rock(i, sgn, 10, 70, 0.6, 3.2);
          }
        } else if (def.biome === 'desert') {
          if (r() < 0.11) veget(i, sgn, 11, 110, [0, 1, 2, 3], [3.2, 7], 0.5, 1.4, 0.3);
          if (r() < 0.55) veget(i, sgn, 8, 120, [4, 5, 6, 7, 8, 9], [0.8, 2.4], 1, 1.5, 0);
          if (r() < 0.5) veget(i, sgn, 6.6, 40, [10, 11], [0.4, 1.0], 1.4, 1.2, 0);
          if (r() < 0.1) rock(i, sgn, 10, 110, 0.5, 4.5);
        }
      }

      // delineator posts
      if (!def.city && i % 8 === 0) for (const sgn of [-1, 1]) {
        if ((sgn < 0 && def.guard === 'L') || (sgn > 0 && def.guard === 'R')) continue;
        const p = pt(i, sgn * (RH + 0.85));
        misc.box(p[0], p[1] + 0.42, p[2], h2[0], h2[1], 0.1, 1.0, 0.05, [0.85, 0.85, 0.82]);
        em.box(p[0] - T[i * 3] * 0.03, p[1] + 0.8, p[2] - T[i * 3 + 2] * 0.03, h2[0], h2[1], 0.07, 0.14, 0.02, sgn > 0 ? [1.6, 0.25, 0.1] : [1.3, 1.3, 1.1]);
      }

      // chevrons on the outside of bends
      if (!def.city && Math.abs(kappa) > 0.0042 && i % 6 === 0) {
        const out = kappa > 0 ? 1 : -1, x = out * (RH + 2.0), p = pt(i, x), uvr = kappa > 0 ? TX.SIGN_UV.chevL : TX.SIGN_UV.chevR;
        const y = p[1] + (out < 0 && def.guard === 'L' ? 1.75 : 1.45);
        const uv = [uvr[0] / 1024, 1 - (uvr[1] + uvr[3]) / 1024, (uvr[0] + uvr[2]) / 1024, 1 - uvr[1] / 1024];
        sign.face([p[0], y, p[2]], [-T[i * 3], 0, -T[i * 3 + 2]], [h2[0] * 0.55, 0, h2[1] * 0.55], [0, 0.55, 0], WHITE, uv);
        misc.box(p[0] + T[i * 3] * 0.05, p[1] + 0.5, p[2] + T[i * 3 + 2] * 0.05, h2[0], h2[1], 0.07, 1.9, 0.07, [0.4, 0.4, 0.4]);
        this.addObstacle(s, x, 0.22);
        // straw bales stacked in front of the sign, as on a closed-road course
        const q = pt(i, out * (RH + 1.5));
        for (const o of [-1.7, 0, 1.7]) {
          const k = 0.85 + r() * 0.3;
          misc.box(q[0] + T[i * 3] * o, q[1] + 0.02, q[2] + T[i * 3 + 2] * o, h2[0], h2[1], 0.62, 0.56, 1.55, [0.62 * k, 0.48 * k, 0.2 * k]);
          ao.ao(q[0] + T[i * 3] * o, q[1] - 0.02, q[2] + T[i * 3 + 2] * o, h2[0], h2[1], 0.75, 1.25);
        }
      }

      // utility poles + wires
      if ((def.biome === 'desert' || def.biome === 'coast') && i % 16 === 0) {
        const pole = (row) => { const q = gpt(row, 12.5), hh = hr(row); return { p: q, h: hh }; };
        const A = pole(i), B = i + 16 < t.n ? pole(i + 16) : null, wood = [0.2, 0.15, 0.11];
        misc.box(A.p[0], A.p[1] + 4.4, A.p[2], A.h[0], A.h[1], 0.24, 9.4, 0.24, wood);
        misc.box(A.p[0], A.p[1] + 8.5, A.p[2], A.h[0], A.h[1], 2.5, 0.14, 0.14, wood);
        this.addObstacle(s, 12.5, 0.28);
        if (B) for (const o of [-1.1, 0, 1.1]) for (let k = 0; k < 6; k++) {
          const f0 = k / 6, f1 = (k + 1) / 6, sag = (f) => 4 * f * (1 - f) * 0.8;
          wires.push(lerp(A.p[0] + A.h[0] * o, B.p[0] + B.h[0] * o, f0), lerp(A.p[1], B.p[1], f0) + 8.6 - sag(f0), lerp(A.p[2] + A.h[1] * o, B.p[2] + B.h[1] * o, f0),
            lerp(A.p[0] + A.h[0] * o, B.p[0] + B.h[0] * o, f1), lerp(A.p[1], B.p[1], f1) + 8.6 - sag(f1), lerp(A.p[2] + A.h[1] * o, B.p[2] + B.h[1] * o, f1));
        }
      }

      // roadside billboards
      if (!def.city && i % 190 === 95) {
        const sgn = def.sea ? 1 : (r() < 0.5 ? -1 : 1), q = gpt(i, sgn * 19), ad = TX.SIGN_UV.ad((r() * 6) | 0);
        const uv = [ad[0] / 1024, 1 - (ad[1] + ad[3]) / 1024, (ad[0] + ad[2]) / 1024, 1 - ad[1] / 1024], y = q[1] + 8;
        sign.face([q[0], y, q[2]], [-T[i * 3], 0, -T[i * 3 + 2]], [h2[0] * 5.2, 0, h2[1] * 5.2], [0, 2.28, 0], WHITE, uv);
        misc.box(q[0] + T[i * 3] * 0.2, y, q[2] + T[i * 3 + 2] * 0.2, h2[0], h2[1], 10.8, 4.9, 0.3, [0.1, 0.1, 0.11]);
        for (const o of [-3.5, 3.5]) misc.box(q[0] + h2[0] * o + T[i * 3] * 0.3, q[1] + 2.8, q[2] + h2[1] * o + T[i * 3 + 2] * 0.3, h2[0], h2[1], 0.35, 6.6, 0.35, [0.16, 0.16, 0.17]);
      }

      // start / finish gantries
      const fin = Math.round(t.finish / STEP), sta = Math.round((START_S + 46) / STEP);
      if (i === fin || i === sta) {
        const uvr = i === fin ? TX.SIGN_UV.finish : TX.SIGN_UV.start, c = pt(i, 0), steel = [0.22, 0.23, 0.25];
        const uv = [uvr[0] / 1024, 1 - (uvr[1] + uvr[3]) / 1024, (uvr[0] + uvr[2]) / 1024, 1 - uvr[1] / 1024];
        for (const sgn of [-1, 1]) { const p = gpt(i, sgn * 7.6); misc.box(p[0], p[1] + 3.6, p[2], h2[0], h2[1], 0.5, 8.2, 0.5, steel); this.addObstacle(s, sgn * 7.6, 0.45); }
        misc.box(c[0], c[1] + 7.0, c[2], h2[0], h2[1], 15.8, 1.5, 0.5, steel);
        sign.face([c[0] - T[i * 3] * 0.27, c[1] + 7.0, c[2] - T[i * 3 + 2] * 0.27], [-T[i * 3], 0, -T[i * 3 + 2]], [h2[0] * 7.5, 0, h2[1] * 7.5], [0, 0.7, 0], WHITE, uv);
      }

      if (def.city) this._cityRow(i, { misc, metal, em, glow, veg, hr, pt, gpt });
    }
    if (def.city) this._cityBuildings(i0, i1, { bld, neon, glow, misc });

    const add = (m) => { if (m) grp.add(m); return m; };
    add(road.build(this.mat.road, 2)); add(sh.build(this.mat.ground, 2));
    add(misc.build(this.mat.misc, 3)); add(metal.build(this.mat.metal, 3)); add(sign.build(this.mat.sign, 1));
    const vm = add(veg.build(this.mat.veg, 3)); if (vm) vm.customDepthMaterial = this.mat.vegDepth;
    add(em.build(this.mat.emissive, 0));
    if (ci === 0) this._startGrid(grp, { paint, decal, misc });
    this._finishLine(i0, i1, decal);
    add(banner.build(this.mat.banner, 2)); add(decal.build(this.mat.decal, 2)); add(paint.build(this.mat.paint, 2));
    const cm = add(crowd.build(this.mat.crowd, 3)); if (cm) cm.customDepthMaterial = this.mat.crowdDepth;
    const gm = add(glow.build(this.mat.glow, 0)); if (gm) gm.renderOrder = 2;
    if (def.city) { add(bld[0].build(this.mat.bld[0], 0)); add(bld[1].build(this.mat.bld[1], 0)); add(neon.build(this.mat.neon, 0)); }
    if (wires.length) { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(wires, 3)); grp.add(new THREE.LineSegments(g, this.mat.wire)); }
    grp.traverse((o) => { if (o.geometry) { o.geometry.computeBoundingSphere(); o.frustumCulled = true; } });
    this.group.add(grp);
    return { grp, s0: i0 * STEP, s1: i1 * STEP };
  }

  // Kerbs, fences, speed signs and — inside spectator zones — barriers, boards and crowd.
  _raceRow(i, zone, B) {
    const t = this.track, def = this.def, r = this.rnd, P = t.pos, T = t.tan, s = i * STEP, kappa = t.curv[i], h = B.hr(i);
    const tx = T[i * 3], tz = T[i * 3 + 2];
    if (!def.city && Math.abs(kappa) > 0.004) {
      const ins = kappa > 0 ? -1 : 1, col = i % 2 ? [0.72, 0.05, 0.04] : [0.88, 0.88, 0.85], up = [t.up[i * 3], t.up[i * 3 + 1], t.up[i * 3 + 2]];
      const a0 = B.pt(i, ins * (RH - 0.02)), a1 = B.pt(i, ins * (RH + 0.9)), b0 = B.pt(i + 1, ins * (RH - 0.02)), b1 = B.pt(i + 1, ins * (RH + 0.9));
      const v = (q, dy) => B.paint.v(q[0], q[1] + dy, q[2], up[0], up[1], up[2], col);
      const A0 = v(a0, 0.03), A1 = v(a1, -0.04), B0 = v(b0, 0.03), B1 = v(b1, -0.04);
      if (ins < 0) B.paint.quad(A1, A0, B0, B1); else B.paint.quad(A0, A1, B1, B0);
    }
    if (!def.city && i % 230 === 60) {
      const p = B.pt(i, RH + 2.3), uvr = TX.SIGN_UV.limit, uv = [uvr[0] / 1024, 1 - (uvr[1] + uvr[3]) / 1024, (uvr[0] + uvr[2]) / 1024, 1 - uvr[1] / 1024];
      B.sign.face([p[0], p[1] + 1.9, p[2]], [-tx, 0, -tz], [h[0] * 0.42, 0, h[1] * 0.42], [0, 0.42, 0], [1, 1, 1], uv);
      B.misc.box(p[0] + tx * 0.05, p[1] + 0.7, p[2] + tz * 0.05, h[0], h[1], 0.07, 2.4, 0.07, [0.4, 0.4, 0.4]);
      this.addObstacle(s, RH + 2.3, 0.2);
    }
    if (!def.city && !zone && i % 2 === 0 && i + 2 < t.n) for (const sgn of [-1, 1]) {
      if ((def.sea && sgn < 0) || t.noise.n2(s / 240 + sgn * 9.1, 3.7) < 0.05) continue;
      const a = B.gpt(i, sgn * 10.1), b = B.gpt(i + 2, sgn * 10.1);
      if ((def.sea && a[1] < 2.5) || t.roadDist(a[0], a[2]) < 7) continue;
      B.misc.box(a[0], a[1] + 0.5, a[2], h[0], h[1], 0.11, 1.3, 0.11, [0.3, 0.235, 0.17]);
      for (const y of [0.38, 0.72, 1.06]) B.wires.push(a[0], a[1] + y, a[2], b[0], b[1] + y, b[2]);
    }
    if (!zone) return;
    for (const sgn of [-1, 1]) {
      if (def.sea && sgn < 0) continue;
      const d0 = def.city ? RH + 1.3 : RH + 2.5;
      const g = (row, d) => { if (def.city) { const q = B.pt(row, sgn * d); q[1] += 0.16; return q; } return B.gpt(row, sgn * d); };
      const a = g(i, d0), b = g(i + 1, d0), mx = (a[0] + b[0]) / 2, my = (a[1] + b[1]) / 2, mz = (a[2] + b[2]) / 2;
      const ux = (b[0] - a[0]) / 2, uy = (b[1] - a[1]) / 2, uz = (b[2] - a[2]) / 2;
      const bi = ((i / 2) | 0) % 8, uvb = TX.bannerUV(bi), mid = (uvb[0] + uvb[2]) / 2, first = sgn < 0 ? i % 2 === 0 : i % 2 === 1;
      const N = [-h[0] * sgn, 0, -h[1] * sgn];
      B.banner.face([mx, my + 0.62, mz], N, [-sgn * ux, -sgn * uy, -sgn * uz], [0, 0.46, 0], [1, 1, 1], [first ? uvb[0] : mid, uvb[1], first ? mid : uvb[2], uvb[3]]);
      B.misc.face([mx - N[0] * 0.03, my + 0.62, mz - N[2] * 0.03], [-N[0], 0, -N[2]], [sgn * ux, sgn * uy, sgn * uz], [0, 0.46, 0], [0.08, 0.08, 0.09]);
      B.metal.box(a[0], a[1] + 0.56, a[2], h[0], h[1], 0.06, 1.16, 0.06, [0.55, 0.57, 0.6]);
      this.addObstacle(s, sgn * d0, 0.5);
      const n = 2 + (r() < 0.75 ? 1 : 0) + (r() < 0.45 ? 1 : 0);
      for (let k = 0; k < n; k++) {
        const d = d0 + 0.7 + r() * 4.2, jit = r() * STEP, q = g(i, d), hh = 1.55 + r() * 0.35, c = 0.7 + r() * 0.4;
        B.crowd.addUV(q[0] + tx * jit, q[1] - 0.03, q[2] + tz * jit, hh * 0.5, hh, TX.crowdUV((r() * TX.CROWD_N) | 0), [c, c, c], r() * 3.14, 2, 1.6 + r());
      }
      // covered grandstand beside the start straight
      if (!def.city && sgn > 0 && s >= START_S + 58 && s < START_S + 130) {
        const base = P[i * 3 + 1], cx = P[i * 3] + tx * STEP / 2, cz = P[i * 3 + 2] + tz * STEP / 2, conc = [0.4, 0.4, 0.42];
        for (let k = 0; k < 5; k++) {
          const d = 15.4 + k * 1.5, top = 0.75 + k * 0.75;
          B.misc.box(cx + h[0] * d, base + (top - 2.5) / 2, cz + h[1] * d, h[0], h[1], 1.5, top + 2.5, STEP + 0.04, conc);
          for (let m = 0; m < 4; m++) {
            const jit = (r() - 0.5) * STEP, dd = d + (r() - 0.5) * 0.7, hh = 1.5 + r() * 0.3, c = 0.7 + r() * 0.4;
            B.crowd.addUV(cx + h[0] * dd + tx * jit, base + top - 0.03, cz + h[1] * dd + tz * jit, hh * 0.5, hh, TX.crowdUV((r() * TX.CROWD_N) | 0), [c, c, c], r() * 3.14, 2, 1.6 + r());
          }
        }
        B.ao.ao(cx + h[0] * 19, base - 0.02, cz + h[1] * 19, h[0], h[1], 6.6, STEP * 0.62);
        B.misc.box(cx + h[0] * 19.3, base + 7.6, cz + h[1] * 19.3, h[0], h[1], 10.2, 0.35, STEP + 0.04, [0.62, 0.08, 0.06], false);
        B.misc.box(cx + h[0] * 14.3, base + 7.2, cz + h[1] * 14.3, h[0], h[1], 0.2, 0.9, STEP + 0.04, [0.9, 0.9, 0.88]);
        B.misc.box(cx + h[0] * 23.3, base + 2.5, cz + h[1] * 23.3, h[0], h[1], 0.25, 10.2, STEP + 0.04, [0.26, 0.27, 0.3]);
        if (i % 4 === 0) B.metal.box(cx + h[0] * 14.6, base + 3.6, cz + h[1] * 14.6, h[0], h[1], 0.16, 8, 0.16, [0.5, 0.52, 0.55]);
      }
    }
  }

  // Painted grid slots, start line and the five-light start gantry.
  _startGrid(grp, B) {
    const t = this.track, o = {}, W = [0.9, 0.9, 0.88];
    const at = (s, x, dy) => { t.sample(s, o); return [o.x + o.rx * x, o.y + o.ry * x + dy, o.z + o.rz * x]; };
    for (let idx = 0; idx < 10; idx++) {
      const s = START_S + (9 - idx) * 4.6, x = idx % 2 ? 1.9 : -1.9;
      const c = at(s + 1.25, x, 0.012), R = [o.rx, o.ry, o.rz], Tn = [o.tx, o.ty, o.tz], U = [o.ux, o.uy, o.uz];
      B.paint.face(c, U, mul3(R, 0.6), mul3(Tn, 0.06), W);
      for (const sd of [-1, 1]) { const q = at(s + 0.85, x + sd * 0.57, 0.012); B.paint.face(q, U, mul3(R, 0.05), mul3(Tn, 0.4), W); }
    }
    this._checker(START_S + 44.4, B.decal);
    // start lights hang under the gantry, facing the grid
    t.sample(START_S + 45, o);
    const hx = -o.tz, hz = o.tx, hl = Math.hypot(hx, hz), rx = hx / hl, rz = hz / hl, cx = o.x - o.tx * 0.5, cy = o.y + 5.55, cz = o.z - o.tz * 0.5;
    B.misc.box(cx, cy, cz, rx, rz, 3.5, 0.82, 0.28, [0.015, 0.015, 0.018], false);
    const geo = this._own(new THREE.CircleGeometry(0.24, 20));
    for (let k = 0; k < 5; k++) {
      const m = this._own(new THREE.MeshBasicMaterial({ color: 0x1a0303 })), mesh = new THREE.Mesh(geo, m);
      mesh.position.set(cx + rx * (k - 2) * 0.64 - o.tx * 0.16, cy, cz + rz * (k - 2) * 0.64 - o.tz * 0.16);
      mesh.lookAt(mesh.position.x - o.tx, mesh.position.y, mesh.position.z - o.tz);
      grp.add(mesh); this.startLights.push(m);
    }
  }

  _checker(s, decal) {
    const t = this.track, o = {}, uvr = TX.SIGN_UV.checker, uv = [uvr[0] / 1024, 1 - (uvr[1] + uvr[3]) / 1024, (uvr[0] + uvr[2]) / 1024, 1 - uvr[1] / 1024];
    t.sample(s, o);
    for (const sd of [-1, 1]) {
      const x = sd * RH / 2;
      decal.face([o.x + o.rx * x, o.y + o.ry * x + 0.015, o.z + o.rz * x], [o.ux, o.uy, o.uz], [o.rx * RH / 2, o.ry * RH / 2, o.rz * RH / 2], [o.tx * 0.9, o.ty * 0.9, o.tz * 0.9], [1, 1, 1], uv);
    }
  }

  _finishLine(i0, i1, decal) {
    const f = this.track.finish;
    if (f >= i0 * STEP && f < i1 * STEP) this._checker(f, decal);
  }

  // Lights 0..n-1 on, the rest dark.
  setStartLights(n) {
    this.startLights.forEach((m, k) => { if (k < n) m.color.setRGB(9, 0.35, 0.15); else m.color.setRGB(0.09, 0.012, 0.012); });
  }

  _cityRow(i, B) {
    const t = this.track, P = t.pos, T = t.tan, r = this.rnd, h = B.hr(i);
    if (i % 12 === 0) {
      const sgn = (i / 12) % 2 ? 1 : -1, p = B.pt(i, sgn * (RH + 0.9)), steel = [0.16, 0.17, 0.19];
      B.metal.box(p[0], p[1] + 4.2, p[2], h[0], h[1], 0.16, 8.4, 0.16, steel);
      B.metal.box(p[0] - h[0] * sgn * 1.4, p[1] + 8.3, p[2] - h[1] * sgn * 1.4, h[0], h[1], 2.9, 0.12, 0.12, steel);
      const lx = p[0] - h[0] * sgn * 2.7, lz = p[2] - h[1] * sgn * 2.7, warm = [3.6, 2.3, 1.0];
      B.em.box(lx, p[1] + 8.18, lz, h[0], h[1], 0.7, 0.1, 0.32, warm, false);
      const c = B.pt(i, sgn * 2.6);
      B.glow.face([c[0], c[1] + 0.03, c[2]], [0, 1, 0], [h[0] * 6.5, 0, h[1] * 6.5], [T[i * 3] * 11, T[i * 3 + 1] * 11, T[i * 3 + 2] * 11], [0.3, 0.19, 0.08], [0, 0, 1, 1]);
      // faint cone of lit rain under the lamp
      B.glow.face([lx, p[1] + 4.3, lz], [-T[i * 3], 0, -T[i * 3 + 2]], [h[0] * 2.6, 0, h[1] * 2.6], [0, 4.2, 0], [0.09, 0.057, 0.026], [0, 0, 1, 1]);
    }
    if (i % 10 === 5) for (const sgn of [-1, 1]) {
      if (r() < 0.45) continue;
      const p = B.pt(i, sgn * (RH + 3.3)), k = 0.35 + r() * 0.2, hh = 4.5 + r() * 2.5;
      B.veg.add(p[0], p[1] + 0.1, p[2], hh * 0.5, hh, (r() * 4) | 0, [k, k, k * 1.05], r() * 3);
    }
  }

  _cityBuildings(i0, i1, B) {
    const t = this.track, P = t.pos, T = t.tan, r = this.rnd, cols = TX.NEON_CELLS;
    const NEON = [[1, 0.18, 0.58], [0.13, 0.9, 1], [1, 0.69, 0.13], [0.6, 0.36, 1], [0.24, 1, 0.48], [1, 0.3, 0.17]];
    for (const sgn of [-1, 1]) for (let row = 0; row < 2; row++) {
      let s = i0 * STEP;
      const sEnd = i1 * STEP;
      while (s < sEnd) {
        const w = 14 + r() * 22, depth = 16 + r() * 12, tall = r() < (row ? 0.4 : 0.14);
        const hgt = row ? (tall ? 70 + r() * 90 : 30 + r() * 35) : (tall ? 45 + r() * 50 : 11 + r() * 24);
        const i = Math.min(t.n - 2, Math.round((s + w / 2) / STEP));
        let hx = -T[i * 3 + 2], hz = T[i * 3]; const l = Math.hypot(hx, hz); hx /= l; hz /= l;
        const tx = hz, tz = -hx;                         // horizontal forward
        const d = RH + 7.4 + depth / 2 + row * 34 + (row ? r() * 10 : 0);
        const cx = P[i * 3] + hx * d * sgn, cz = P[i * 3 + 2] + hz * d * sgn, y0 = P[i * 3 + 1] - 1.5;
        if (row === 0 || t.roadDist(cx, cz) > 20) {
          const st = r() < 0.45 ? 1 : 0, b = B.bld[st], k = 0.7 + r() * 0.5, col = [k, k * (0.95 + r() * 0.1), k];
          const uo = Math.floor(r() * 8) / 8, vo = Math.floor(r() * 8) / 8, U = (m) => m / 17, V = (m) => m / 25;
          const faces = [
            [[-hx * sgn, -hz * sgn], [tx * sgn, tz * sgn], w, -depth / 2],   // street front
            [[hx * sgn, hz * sgn], [-tx * sgn, -tz * sgn], w, -depth / 2],   // back
            [[tx, tz], [hx, hz], depth, -w / 2], [[-tx, -tz], [-hx, -hz], depth, -w / 2],
          ];
          for (const [n, u, span, off] of faces) {
            const fx = cx - n[0] * off, fz = cz - n[1] * off;
            // U = horizontal (u), V = up ; need U x V = N
            const Uv = [u[0] * span / 2, 0, u[1] * span / 2], Vv = [0, hgt / 2, 0];
            const cr = [Uv[1] * Vv[2] - Uv[2] * Vv[1], Uv[2] * Vv[0] - Uv[0] * Vv[2], Uv[0] * Vv[1] - Uv[1] * Vv[0]];
            const flip = cr[0] * n[0] + cr[2] * n[1] < 0;
            const Uf = flip ? [-Uv[0], 0, -Uv[2]] : Uv;
            b.face([fx, y0 + hgt / 2, fz], [n[0], 0, n[1]], Uf, Vv, col, [uo, vo, uo + U(span), vo + V(hgt)]);
          }
          b.face([cx, y0 + hgt, cz], [0, 1, 0], [hx * depth / 2, 0, hz * depth / 2], [tx * w / 2, 0, tz * w / 2], mul3(col, 0.4), [0.01, 0.01, 0.012, 0.012]);
          if (row === 0 && r() < 0.62) {
            const cell = (r() * cols) | 0, nw = 3.4 + r() * 4, nh = nw * 0.56, ny = y0 + 4.5 + r() * Math.min(9, hgt - 8);
            const off = (r() - 0.5) * (w - nw - 1), fx = cx - hx * sgn * (depth / 2 + 0.2) + tx * off, fz = cz - hz * sgn * (depth / 2 + 0.2) + tz * off;
            const u0 = (cell % 3) / 3, v1 = 1 - ((cell / 3) | 0) * 0.25, uv = [u0, v1 - 0.25, u0 + 1 / 3, v1];
            B.neon.face([fx, ny, fz], [-hx * sgn, 0, -hz * sgn], [-tx * sgn * nw / 2, 0, -tz * sgn * nw / 2], [0, nh / 2, 0], [1, 1, 1], uv);
            const nc = mul3(NEON[cell % 6], 0.2), gx = P[i * 3] + hx * sgn * 2.4 + tx * off, gz = P[i * 3 + 2] + hz * sgn * 2.4 + tz * off;
            B.glow.face([gx, P[i * 3 + 1] + 0.035, gz], [0, 1, 0], [hx * 5.5, 0, hz * 5.5], [tx * 9, 0, tz * 9], nc, [0, 0, 1, 1]);
          }
        }
        s += w + (r() < 0.2 ? 6 + r() * 6 : 0.5);
      }
    }
  }

  static rocks() {
    if (World._rocks) return World._rocks;
    const out = [], n = new Noise(99);
    for (let k = 0; k < 4; k++) {
      let g = new THREE.IcosahedronGeometry(1, 1);
      const p = g.attributes.position, v = new THREE.Vector3();
      for (let i = 0; i < p.count; i++) {
        v.fromBufferAttribute(p, i);
        const d = 1 + 0.32 * n.fbm(v.x * 1.3 + k * 9, v.y * 1.3 + v.z * 1.7, 3) + 0.14 * n.n2(v.z * 3 + k, v.x * 3);
        v.multiplyScalar(d); p.setXYZ(i, v.x, v.y * 0.75, v.z);
      }
      g.deleteAttribute('normal'); g.deleteAttribute('uv');
      g = mergeVertices(g, 1e-3); g.computeVertexNormals();
      out.push(g);
    }
    return (World._rocks = out);
  }

  // Show only the chunks around the player; keep the sea centred on the camera.
  update(s, cam, dt, viewDist) {
    for (const c of this.chunks) c.grp.visible = c.s1 > s - 260 && c.s0 < s + viewDist;
    for (const a of this.aoMeshes) a.m.visible = a.s1 > s - 260 && a.s0 < s + viewDist;
    if (this.water) {
      this.water.position.x = Math.round(cam.position.x / 18) * 18; this.water.position.z = Math.round(cam.position.z / 18) * 18;
      this.waterNormal.offset.x += dt * 0.012; this.waterNormal.offset.y += dt * 0.007;
    }
  }

  dispose() {
    this.group.traverse((o) => { if (o.geometry) o.geometry.dispose(); });
    for (const d of this.disposables) d.dispose();
  }
}
