// Bikes, riders and traffic are modelled in code: extruded side profiles
// for bodywork, primitives for running gear, and morph targets for the
// rider's punch / kick / run poses.
// Model space: +Z forward, +Y up, +X is the rider's LEFT.
import * as THREE from 'three';
import { mergeGeometries, toCreasedNormals } from 'three/addons/utils/BufferGeometryUtils.js';
import * as TX from './textures.js';
import { lerp, smoothstep } from './util.js';

const V = (x, y, z) => new THREE.Vector3(x, y, z);
const YAX = V(0, 1, 0);
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion();

// Graphics tier, set from main when the quality is applied. HI (High/Ultra) turns on clearcoat paint, procedural leather
// and tyre-tread bump; MID (Medium and up) adds the headlight shafts. Low/Medium keep standard PBR and vertex colours.
let HI = false, MID = false;
export function setGfx(q) {
  const hi = (q.road || 1024) >= 2048, mid = !!q.post;
  if (hi === HI && mid === MID) return;
  HI = hi; MID = mid; dropShared();
}

// Every part ends up as non-indexed position + normal + colour + aFx, plus uv for the weapons.
// aFx = per-vertex material hints read by the patched shaders: (u, v, mode) for tyres and leather seams, (roughness, 0, 2) for polished metal.
function fin(g, keepUV = false) {
  const ud = g.userData, col = ud.col || [1, 1, 1], fx = ud.fx || [0, 0, 0], fxu = ud.fxu, colFn = ud.colFn, uvFn = ud.uvFn;
  if (g.index) g = g.toNonIndexed();
  const uv = g.attributes.uv ? g.attributes.uv.array : null;
  for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'normal') g.deleteAttribute(k);
  if (!g.attributes.normal) g.computeVertexNormals();
  const P = g.attributes.position, n = P.count, c = new Float32Array(n * 3), f = new Float32Array(n * 3), t = keepUV ? new Float32Array(n * 2) : null;
  for (let i = 0; i < n; i++) {
    const cc = colFn ? colFn(P.getX(i), P.getY(i), P.getZ(i)) : col;
    c[i * 3] = cc[0]; c[i * 3 + 1] = cc[1]; c[i * 3 + 2] = cc[2];
    if (fxu !== undefined && uv) { f[i * 3] = uv[i * 2]; f[i * 3 + 1] = uv[i * 2 + 1]; f[i * 3 + 2] = fxu; } else { f[i * 3] = fx[0]; f[i * 3 + 1] = fx[1]; f[i * 3 + 2] = fx[2]; }
    if (t) {
      const q = uvFn ? uvFn(P.getX(i), P.getY(i), P.getZ(i), uv ? uv[i * 2] : 0, uv ? uv[i * 2 + 1] : 0) : uv ? [uv[i * 2], uv[i * 2 + 1]] : [0, 0];
      t[i * 2] = q[0]; t[i * 2 + 1] = q[1];
    }
  }
  g.setAttribute('color', new THREE.BufferAttribute(c, 3));
  g.setAttribute('aFx', new THREE.BufferAttribute(f, 3));
  if (t) g.setAttribute('uv', new THREE.BufferAttribute(t, 2));
  return g;
}
const merge = (list, uv = false) => mergeGeometries(list.map((g) => fin(g, uv)));
const C = (g, r, gg = r, b = r) => { g.userData.col = [r, gg, b]; return g; };
const POL = (g, rough = 0.12) => { g.userData.fx = [rough, 0, 2]; return g; };      // polished metal: shader sets metalness 0.95 and this roughness
const FXU = (g, mode) => { g.userData.fxu = mode; return g; };                    // aFx = (uv, mode): tyre tread, leather seams
const FXM = (g, mode) => { g.userData.fx = [0, 0, mode]; return g; };              // constant mode (1 = matte armour pad on leather)
const clamp01 = (x) => Math.max(0, Math.min(1, x));
function place(g, x, y, z, rx = 0, ry = 0, rz = 0, sx = 1, sy = 1, sz = 1) {
  g.applyMatrix4(_m.compose(V(x, y, z), _q.setFromEuler(new THREE.Euler(rx, ry, rz)), V(sx, sy, sz)));
  return g;
}
function span(g, A, B) {
  const d = B.clone().sub(A), len = d.length();
  _q.setFromUnitVectors(YAX, d.normalize());
  g.applyMatrix4(_m.compose(A.clone().add(B).multiplyScalar(0.5), _q, V(1, len, 1)));
  return g;
}
const limb = (A, B, rA, rB, seg = 10) => span(new THREE.CylinderGeometry(rB, rA, 1, seg, 1), A, B);
function ball(P, r, sx = 1, sy = 1, sz = 1) { const g = new THREE.SphereGeometry(r, 12, 9); g.scale(sx, sy, sz); g.translate(P.x, P.y, P.z); return g; }
const box = (w, h, d, x, y, z, rx = 0, ry = 0, rz = 0) => place(new THREE.BoxGeometry(w, h, d), x, y, z, rx, ry, rz);
function disc(r, w, x, y, z, seg = 20) { const d = new THREE.CylinderGeometry(r, r, w, seg); d.rotateZ(Math.PI / 2); d.translate(x, y, z); return d; }

// Extrude a closed side profile ([z, y] points) across the vehicle's width.
function profile(pts, width, bevel, o = {}) {
  const sh = new THREE.Shape();
  sh.moveTo(pts[0][0], pts[0][1]);
  if (o.spline) sh.splineThru(pts.slice(1).concat([pts[0]]).map((p) => new THREE.Vector2(p[0], p[1])));
  else { for (let i = 1; i < pts.length; i++) sh.lineTo(pts[i][0], pts[i][1]); sh.closePath(); }
  const depth = Math.max(0.001, width - 2 * bevel);
  const g = new THREE.ExtrudeGeometry(sh, { depth, bevelEnabled: bevel > 0, bevelThickness: bevel, bevelSize: bevel * 0.8, bevelOffset: -bevel * 0.8, bevelSegments: 4, curveSegments: 5, steps: 1 });
  g.translate(0, 0, -depth / 2); g.rotateY(-Math.PI / 2);
  if (o.taper) { const p = g.attributes.position; for (let i = 0; i < p.count; i++) p.setX(i, p.getX(i) * o.taper(p.getZ(i), p.getY(i))); }
  g.deleteAttribute('normal'); g.deleteAttribute('uv');
  return toCreasedNormals(g, o.crease || 0.6);
}

// ------------------------------------------------------------------ bike
const GOLD = [0.95, 0.62, 0.16], ALU = [0.5, 0.52, 0.56], TI = [0.72, 0.68, 0.64];
let BIKE = null;
function bikeGeo() {
  if (BIKE) return BIKE;
  const paint = [], dark = [], chrome = [], glass = [], head = [], tail = [];
  // bodywork
  paint.push(profile([[1.03, 0.85], [0.9, 0.97], [0.64, 1.03], [0.44, 0.98], [0.26, 0.87], [0.1, 0.78], [-0.02, 0.6], [0.1, 0.52], [0.38, 0.56], [0.56, 0.62], [0.74, 0.68], [0.9, 0.72]],
    0.4, 0.045, { spline: true, taper: (z) => 1 - 0.58 * smoothstep(0.5, 1.03, z) }));
  paint.push(C(profile([[0.56, 0.63], [0.38, 0.57], [0.1, 0.53], [-0.02, 0.61], [-0.2, 0.46], [-0.3, 0.27], [0.0, 0.19], [0.34, 0.235], [0.44, 0.42]],
    0.33, 0.04, { spline: true, taper: (z, y) => lerp(0.78, 1, smoothstep(0.2, 0.5, y)) }), 0.07));
  paint.push(profile([[0.44, 0.95], [0.3, 1.045], [0.1, 1.065], [-0.08, 1.015], [-0.19, 0.9], [-0.17, 0.8], [0.08, 0.79], [0.3, 0.86]],
    0.37, 0.06, { spline: true, taper: (z, y) => lerp(0.68, 1, smoothstep(-0.19, 0.12, z)) * (1 - 0.15 * Math.exp(-((z + 0.02) * (z + 0.02)) / 0.012) * (1 - smoothstep(0.82, 0.96, y))) }));
  paint.push(profile([[-0.15, 0.8], [-0.52, 0.795], [-0.6, 0.86], [-0.84, 0.955], [-1.13, 1.035], [-1.07, 0.93], [-0.8, 0.8], [-0.5, 0.7], [-0.17, 0.66]],
    0.25, 0.03, { taper: (z) => lerp(1, 0.42, smoothstep(-0.7, -1.13, z)) }));
  { const f = new THREE.TorusGeometry(0.345, 0.026, 6, 16, 1.9); f.rotateZ(0.45); f.rotateY(-Math.PI / 2); f.scale(3.2, 1, 1); f.translate(0, 0.31, 0.74); paint.push(f); }
  for (const s of [1, -1]) paint.push(ball(V(s * 0.315, 1.085, 0.69), 0.045, 0.9, 0.62, 0.35));

  // tyres, seat, engine, plastics
  const TYRE = 0.016, PL = 0.028;
  const rotorCaliper = () => { chrome.push(POL(C(box(0.03, 0.08, 0.06, -0.115, 0.3, -0.76), ...GOLD), 0.3)); dark.push(C(limb(V(-0.115, 0.34, -0.76), V(-0.16, 0.42, -0.5), 0.005, 0.005, 4), 0.03)); };
  // drilled brake rotor: polished ring, dark hub, a ring of cross-drilled holes on the outer face
  const rotor = (x, y, z, R, side) => {
    chrome.push(POL(C(disc(R, 0.007, x, y, z, 28), 0.62, 0.63, 0.66), 0.28));
    dark.push(C(disc(R * 0.5, 0.011, x + side * 0.0008, y, z, 18), 0.03));
    for (let k = 0; k < 14; k++) {
      const a = k / 14 * Math.PI * 2, h = new THREE.CircleGeometry(R * 0.05, 5); h.rotateY(side * Math.PI / 2);
      h.translate(x + side * 0.0042, y + Math.cos(a) * R * 0.76, z + Math.sin(a) * R * 0.76); dark.push(C(h, 0.015));
    }
  };
  { const t = new THREE.TorusGeometry(0.243, 0.068, 12, 30); t.rotateY(Math.PI / 2); t.scale(1.15, 1, 1); t.translate(0, 0.311, 0.74); dark.push(FXU(C(t, TYRE), 1)); }
  { const t = new THREE.TorusGeometry(0.232, 0.088, 12, 30); t.rotateY(Math.PI / 2); t.scale(1.2, 1, 1); t.translate(0, 0.32, -0.68); dark.push(FXU(C(t, TYRE), 1)); }
  dark.push(C(profile([[-0.15, 0.885], [-0.5, 0.825], [-0.56, 0.8], [-0.15, 0.8]], 0.25, 0.02), 0.02));
  dark.push(C(profile([[-0.61, 0.875], [-0.84, 0.965], [-0.96, 0.995], [-0.94, 1.015], [-0.82, 0.985], [-0.6, 0.9]], 0.15, 0.015), 0.02));
  dark.push(C(box(0.29, 0.42, 0.5, 0, 0.5, 0.04), 0.04));
  dark.push(C(box(0.3, 0.26, 0.035, 0, 0.5, 0.4, -0.35, 0, 0), 0.03));
  dark.push(C(box(0.27, 0.035, 0.075, 0, 0.99, 0.5), PL));
  { const h = new THREE.TorusGeometry(0.35, 0.02, 5, 12, 1.3); h.rotateZ(1.1); h.rotateY(-Math.PI / 2); h.scale(4.4, 1, 1); h.translate(0, 0.32, -0.68); dark.push(C(h, PL)); }
  dark.push(C(limb(V(0, 0.92, -0.98), V(0, 0.76, -1.12), 0.02, 0.016, 6), PL));
  dark.push(C(box(0.16, 0.105, 0.012, 0, 0.72, -1.135, -0.3, 0, 0), 0.8));
  dark.push(C(disc(0.1, 0.012, 0.1, 0.32, -0.68, 18), 0.12, 0.1, 0.05));
  dark.push(C(limb(V(0.1, 0.5, -0.18), V(0.1, 0.42, -0.68), 0.008, 0.008, 5), 0.05));
  dark.push(C(limb(V(0.1, 0.36, -0.18), V(0.1, 0.22, -0.68), 0.008, 0.008, 5), 0.05));
  for (const s of [1, -1]) {
    chrome.push(POL(C(limb(V(s * 0.1, 0.63, 0.627), V(s * 0.1, 0.99, 0.5), 0.03, 0.03, 10), ...GOLD), 0.14));
    chrome.push(POL(C(limb(V(s * 0.1, 0.311, 0.74), V(s * 0.1, 0.63, 0.627), 0.021, 0.021, 10), 0.95), 0.12));
    chrome.push(C(limb(V(s * 0.16, 0.9, 0.4), V(s * 0.15, 0.46, -0.2), 0.042, 0.046, 6), ...ALU));
    chrome.push(C(limb(V(s * 0.11, 0.45, -0.2), V(s * 0.11, 0.32, -0.68), 0.036, 0.03, 6), ...ALU));
    rotor(s * 0.085, 0.311, 0.74, 0.128, s);
    chrome.push(POL(C(box(0.034, 0.08, 0.05, s * 0.112, 0.262, 0.655, 0.35, 0, 0), ...GOLD), 0.3), POL(C(box(0.02, 0.05, 0.075, s * 0.112, 0.235, 0.672, 0.35, 0, 0), ...GOLD), 0.3));
    dark.push(C(disc(0.008, 0.012, s * 0.128, 0.265, 0.66, 8), 0.05));
    // tank: knee grips, and a little to see on the fairing: panel screws
    dark.push(C(box(0.016, 0.11, 0.2, s * 0.138, 0.9, -0.03), 0.018));
    dark.push(C(limb(V(s * 0.1, 0.975, 0.5), V(s * 0.33, 0.955, 0.415), 0.014, 0.014, 6), PL));
    dark.push(C(limb(V(s * 0.24, 0.962, 0.447), V(s * 0.34, 0.954, 0.411), 0.021, 0.021, 8), 0.015));
    dark.push(C(limb(V(s * 0.17, 0.42, -0.3), V(s * 0.27, 0.42, -0.3), 0.014, 0.014, 6), 0.2));
    dark.push(C(limb(V(s * 0.15, 1.0, 0.72), V(s * 0.3, 1.08, 0.7), 0.01, 0.01, 5), PL));
  }
  rotor(-0.1, 0.32, -0.68, 0.105, -1);
  // header pipe heat-blues towards the engine: blue -> purple -> straw -> bare titanium
  { const g = limb(V(-0.13, 0.27, 0.1), V(-0.17, 0.33, -0.34), 0.03, 0.032, 10);
    const stops = [[0, TI], [0.35, [0.82, 0.66, 0.34]], [0.58, [0.56, 0.32, 0.6]], [0.82, [0.2, 0.3, 0.74]], [1, [0.1, 0.17, 0.46]]];
    g.userData.colFn = (x, y, z) => { const t = clamp01((z + 0.34) / 0.44); for (let i = 1; i < stops.length; i++) if (t <= stops[i][0]) { const u = (t - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]), A = stops[i - 1][1], B = stops[i][1]; return [lerp(A[0], B[0], u), lerp(A[1], B[1], u), lerp(A[2], B[2], u)]; } return stops[4][1]; };
    chrome.push(POL(g, 0.3)); }
  { const g = limb(V(-0.185, 0.36, -0.36), V(-0.2, 0.585, -0.84), 0.058, 0.064, 14);          // muffler: faint bluing at the inlet end
    g.userData.colFn = (x, y, z) => { const t = clamp01(1 - (z + 0.36) / 0.2); return [lerp(TI[0], 0.3, t * 0.7), lerp(TI[1], 0.38, t * 0.7), lerp(TI[2], 0.62, t * 0.7)]; };
    chrome.push(POL(g, 0.32)); }
  dark.push(C(box(0.014, 0.05, 0.28, -0.262, 0.47, -0.58, 0, 0, 0.12), 0.03));                // heat shield
  // ribbed cylinder block: fin stack down the front of the engine
  for (let k = 0; k < 11; k++) { const y = 0.34 + k * 0.03; chrome.push(POL(C(box(0.3, 0.011, 0.075, 0, y, 0.42 - 0.343 * (y - 0.5) + 0.02), ...ALU), 0.5)); }
  chrome.push(POL(C(new THREE.CylinderGeometry(0.036, 0.036, 0.012, 14).translate(0, 1.066, 0.2), 0.82), 0.16));   // filler cap
  rotorCaliper();
  chrome.push(C(limb(V(-0.2, 0.572, -0.815), V(-0.2, 0.585, -0.84), 0.065, 0.065, 14), 0.42, 0.48, 0.72));
  dark.push(C(limb(V(-0.2, 0.585, -0.84), V(-0.2, 0.59, -0.851), 0.05, 0.045, 12), 0.01));

  // rear shock, engine covers, rear-set plates, levers, clocks, indicators
  dark.push(C(box(0.17, 0.075, 0.05, 0, 1.035, 0.6, -0.5, 0, 0), 0.02));
  for (const s of [1, -1]) {
    chrome.push(C(disc(0.085, 0.02, s * 0.15, 0.42, 0.02, 14), ...ALU), C(disc(0.06, 0.02, s * 0.15, 0.5, -0.14, 12), ...ALU));
    chrome.push(C(box(0.012, 0.17, 0.11, s * 0.19, 0.47, -0.27), ...ALU));
    chrome.push(C(limb(V(s * 0.2, 0.965, 0.47), V(s * 0.345, 0.95, 0.455), 0.006, 0.006, 5), 0.8));
    dark.push(C(box(0.05, 0.022, 0.03, s * 0.1, 0.915, -1.04), 0.95, 0.42, 0.04));
    dark.push(C(box(0.022, 0.05, 0.2, s * 0.125, 0.5, -0.02), 0.05));
  }
  dark.push(C(box(0.1, 0.012, 0.3, -0.2, 0.52, -0.6, 0.44, 0, 0), 0.03));
  glass.push(profile([[0.9, 0.975], [0.74, 1.13], [0.58, 1.235], [0.5, 1.225], [0.56, 1.1], [0.62, 1.03]], 0.3, 0.012, { spline: true, taper: (z, y) => lerp(1, 0.55, smoothstep(1.0, 1.235, y)) }));
  for (const s of [1, -1]) { const h = new THREE.SphereGeometry(0.058, 10, 8); h.scale(1.25, 0.62, 0.5); h.translate(s * 0.075, 0.8, 0.965); head.push(h); }
  tail.push(box(0.12, 0.035, 0.03, 0, 0.985, -1.115));

  // cast wheel, origin at the hub, axle along X
  const rim = [];
  { const t = new THREE.TorusGeometry(0.198, 0.026, 6, 24); t.rotateY(Math.PI / 2); t.scale(1.6, 1, 1); rim.push(t); }
  rim.push(disc(0.05, 0.13, 0, 0, 0, 10));
  for (let k = 0; k < 3; k++) rim.push(place(new THREE.BoxGeometry(0.03, 0.4, 0.035), 0, 0, 0, k * Math.PI / 3, 0, 0));

  BIKE = { paint: merge(paint), dark: merge(dark), chrome: merge(chrome), glass: merge(glass), head: merge(head), tail: merge(tail), rim: merge(rim) };
  return BIKE;
}

// ----------------------------------------------------------------- rider
// The rider is built from a small skeleton. Arms and legs are solved with
// two-bone IK so every pose keeps the same human limb lengths; each pose is
// then baked into a morph target with identical topology.
const ARM = [0.285, 0.255], LEG = [0.44, 0.43];
export const HEAD_RIDE = V(0, 1.535, 0.175), HEAD_TUCK = V(0, 1.4, 0.31), HEAD_RUN = V(0, 1.665, 0.07);
export const HAND_REST = { 1: V(0.3, 0.985, 0.43), [-1]: V(-0.3, 0.985, 0.43) };
export const HAND_PUNCH = { 1: V(0.82, 1.25, 0.1), [-1]: V(-0.82, 1.25, 0.1) };
export const HAND_RAISE = { 1: V(0.44, 1.7, -0.06), [-1]: V(-0.44, 1.7, -0.06) };

function ik(A, C, l1, l2, pole) {
  const d = C.clone().sub(A), L = Math.min(d.length(), (l1 + l2) * 0.998), n = d.normalize();
  const a = (l1 * l1 - l2 * l2 + L * L) / (2 * L), h = Math.sqrt(Math.max(0, l1 * l1 - a * a));
  const p = pole.clone().addScaledVector(n, -pole.dot(n)).normalize();
  return A.clone().addScaledVector(n, a).addScaledVector(p, h);
}

function riderJoints(pose) {
  const J = {}, arm = (sg, pole) => { J['el' + sg] = ik(J['sh' + sg], J['ha' + sg], ARM[0], ARM[1], pole); };
  const leg = (sg, pole) => { J['kn' + sg] = ik(J['hp' + sg], J['an' + sg], LEG[0], LEG[1], pole); };
  if (pose === 'runA' || pose === 'runB' || pose === 'sprawl') {
    const a = pose === 'runA' ? 1 : -1, flat = pose === 'sprawl';
    J.hip = V(0, 0.95, 0); J.chest = V(0, 1.43, flat ? 0.02 : 0.05); J.neck = V(0, 1.545, flat ? 0.03 : 0.06); J.head = HEAD_RUN.clone();
    for (const sg of [1, -1]) {
      const k = sg * a, fwd = k > 0;
      J['sh' + sg] = V(sg * 0.2, 1.445, J.chest.z);
      J['hp' + sg] = V(sg * 0.105, 0.93, 0);
      if (flat) {
        J['ha' + sg] = V(sg * 0.62, sg > 0 ? 1.62 : 1.28, 0.12); arm(sg, V(0, -0.3, -1));
        J['an' + sg] = V(sg * (sg > 0 ? 0.3 : 0.2), 0.12, sg > 0 ? 0.1 : -0.06); leg(sg, V(sg * 0.4, 0, 1));
        J['to' + sg] = J['an' + sg].clone().add(V(sg * 0.06, -0.04, 0.17));
      } else {
        J['ha' + sg] = V(sg * 0.27, 1.1, fwd ? -0.2 : 0.3); arm(sg, V(sg * 0.3, 0, -1));
        J['an' + sg] = fwd ? V(sg * 0.11, 0.13, 0.22) : V(sg * 0.11, 0.32, -0.42); leg(sg, V(0, 0.1, 1));
        J['to' + sg] = J['an' + sg].clone().add(fwd ? V(0, -0.06, 0.19) : V(0, -0.14, 0.12));
      }
    }
    return J;
  }
  const tuck = pose === 'tuck', sgA = pose.endsWith('L') ? 1 : pose.endsWith('R') ? -1 : 0;
  const punch = pose.startsWith('punch'), raise = pose.startsWith('raise'), kick = pose.startsWith('kick');
  const sx = (punch ? 0.1 : raise ? 0.04 : kick ? -0.05 : 0) * sgA;      // the torso leans into a blow and away from a kick
  J.hip = V(0, 0.9, -0.34);
  J.chest = tuck ? V(0, 1.17, 0.1) : V(sx, 1.285, 0.0);
  J.neck = tuck ? V(0, 1.275, 0.215) : V(sx * 1.1, 1.405, 0.085);
  J.head = tuck ? HEAD_TUCK.clone() : HEAD_RIDE.clone().add(V(sx * 1.2, 0, 0));
  for (const sg of [1, -1]) {
    J['sh' + sg] = tuck ? V(sg * 0.2, 1.185, 0.13) : V(sg * 0.2 + sx, 1.3 + (raise && sg === sgA ? 0.03 : 0), 0.03);
    J['ha' + sg] = HAND_REST[sg].clone(); let pole = V(sg * 0.85, -0.5, -0.25);
    if (sg === sgA && punch) { J['ha' + sg] = HAND_PUNCH[sg].clone(); pole = V(0, -0.6, -0.8); }
    if (sg === sgA && raise) { J['ha' + sg] = HAND_RAISE[sg].clone(); pole = V(sg * 0.9, -0.2, -0.5); }
    arm(sg, pole);
    J['hp' + sg] = V(sg * 0.105, 0.88, -0.34);
    if (sg === sgA && kick) {
      J['an' + sg] = V(sg * 0.82, 0.63, 0.02); leg(sg, V(0, 1, 0.2)); J['to' + sg] = J['an' + sg].clone().add(V(sg * 0.17, 0.06, 0.03));
    } else {
      J['an' + sg] = V(sg * 0.2, 0.43, -0.29); leg(sg, V(sg * 0.42, 0.35, 1)); J['to' + sg] = J['an' + sg].clone().add(V(sg * 0.01, -0.05, 0.19));
    }
  }
  return J;
}

// Tube with a muscle profile: radii are sampled evenly from A to B.
function tube(A, B, radii, seg = 12) {
  const pts = radii.map((r, i) => new THREE.Vector2(r, i / (radii.length - 1) - 0.5));
  return span(new THREE.LatheGeometry(pts, seg), A, B);
}

// Lofted torso: elliptical sections along the spine, flatter at the front than the back.
// Each ring repeats its first vertex at the end so the uv (u round the body, v along it) wraps cleanly for the leather seams.
function loft(sections, seg = 18) {
  const pos = [], idx = [], col = [], uvs = [], W = seg + 1;
  sections.forEach((s, r) => {
    for (let i = 0; i <= seg; i++) {
      const th = (i % seg) / seg * Math.PI * 2, cx = Math.cos(th), sy = Math.sin(th);
      const dep = sy >= 0 ? s.back : s.front;
      const p = s.c.clone().addScaledVector(s.x, cx * s.a).addScaledVector(s.d, sy * dep);
      pos.push(p.x, p.y, p.z); col.push(s.col, s.col, s.col); uvs.push(i / seg, r / (sections.length - 1));
    }
  });
  for (let r = 0; r < sections.length - 1; r++) for (let i = 0; i < seg; i++) {
    const a = r * W + i, b = a + 1, c = a + W, d = b + W;
    idx.push(a, b, c, b, d, c);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('ringCol', new THREE.Float32BufferAttribute(col, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  g.setIndex(idx); g.computeVertexNormals();
  const nn = g.attributes.normal;                      // the duplicated seam column shares one smooth normal
  for (let r = 0; r < sections.length; r++) {
    const A = r * W, B = r * W + seg, x = nn.getX(A) + nn.getX(B), y = nn.getY(A) + nn.getY(B), z = nn.getZ(A) + nn.getZ(B), l = Math.hypot(x, y, z) || 1;
    nn.setXYZ(A, x / l, y / l, z / l); nn.setXYZ(B, x / l, y / l, z / l);
  }
  return g;
}
// like fin(), but keeps the per-ring colours a loft carries
function finLoft(g) {
  const n = g.toNonIndexed(), c = n.attributes.ringCol, uv = n.attributes.uv, f = new Float32Array(c.count * 3);
  for (let i = 0; i < c.count; i++) { f[i * 3] = uv.getX(i); f[i * 3 + 1] = uv.getY(i); f[i * 3 + 2] = 2; }     // mode 2: torso, seams run on the ring grid
  n.deleteAttribute('ringCol'); n.deleteAttribute('uv'); n.setAttribute('color', c); n.setAttribute('aFx', new THREE.BufferAttribute(f, 3));
  return n;
}

function riderParts(pose) {
  const J = riderJoints(pose), jacket = [], dark = [], skin = [];
  const BLK = 0.045, PANT = 0.04, BOOT = 0.022, PAD = 0.3, YOKE = 0.28;
  const X = V(1, 0, 0), spine = J.chest.clone().sub(J.hip).normalize(), back = V(0, spine.z, -spine.y);
  const up2 = J.neck.clone().sub(J.chest).normalize(), back2 = V(0, up2.z, -up2.y);
  const at = (f, hunch) => J.hip.clone().lerp(J.chest, f).addScaledVector(back, hunch);
  // pelvis -> waist -> ribs -> chest -> shoulders -> collar
  const torso = loft([
    { c: at(-0.1, 0), x: X, d: back, a: 0.15, back: 0.13, front: 0.105, col: PANT },
    { c: at(0.06, 0.005), x: X, d: back, a: 0.168, back: 0.128, front: 0.108, col: PANT },
    { c: at(0.2, 0.012), x: X, d: back, a: 0.158, back: 0.118, front: 0.1, col: BLK },
    { c: at(0.24, 0.014), x: X, d: back, a: 0.156, back: 0.116, front: 0.1, col: 1 },
    { c: at(0.44, 0.028), x: X, d: back, a: 0.16, back: 0.118, front: 0.105, col: 1 },
    { c: at(0.66, 0.034), x: X, d: back, a: 0.185, back: 0.128, front: 0.118, col: 1 },
    { c: at(0.8, 0.03), x: X, d: back, a: 0.2, back: 0.13, front: 0.121, col: 1 },
    { c: at(0.84, 0.029), x: X, d: back, a: 0.204, back: 0.13, front: 0.122, col: YOKE },
    { c: at(1.0, 0.016), x: X, d: back, a: 0.196, back: 0.118, front: 0.104, col: YOKE },
    { c: J.chest.clone().lerp(J.neck, 0.45).addScaledVector(back2, 0.008), x: X, d: back2, a: 0.12, back: 0.092, front: 0.08, col: YOKE },
    { c: J.chest.clone().lerp(J.neck, 0.86), x: X, d: back2, a: 0.07, back: 0.068, front: 0.064, col: BLK },
    { c: J.chest.clone().lerp(J.neck, 1.02), x: X, d: back2, a: 0.066, back: 0.064, front: 0.06, col: BLK },
  ]);
  // aero hump between the shoulder blades
  { const a = at(0.62, 0.115), b = at(0.98, 0.14);
    jacket.push(C(tube(a, b, [0.02, 0.066, 0.08, 0.066, 0.03], 10), YOKE)); }
  // neck and the lower half of the head
  skin.push(tube(J.chest.clone().lerp(J.neck, 0.8), J.head.clone().lerp(J.neck, 0.35), [0.054, 0.05, 0.052], 10));
  for (const sg of [1, -1]) {
    const sh = J['sh' + sg], el = J['el' + sg], ha = J['ha' + sg], hp = J['hp' + sg], kn = J['kn' + sg], an = J['an' + sg], to = J['to' + sg];
    const out = V(sg, 0, 0), fore = ha.clone().sub(el).normalize(), shinD = an.clone().sub(kn).normalize(), footD = to.clone().sub(an).normalize();
    // shoulder, upper arm, elbow, forearm
    jacket.push(FXM(C(ball(sh, 0.088, 1, 0.96, 1), YOKE), 1), FXM(C(ball(sh.clone().add(V(sg * 0.026, 0.03, 0)), 0.078, 1, 0.6, 1.05), 0.1), 1));
    jacket.push(FXU(tube(sh, el, [0.08, 0.079, 0.07, 0.064, 0.06]), 3), ball(el, 0.061));
    jacket.push(FXM(C(ball(el.clone().addScaledVector(out, 0.03).add(V(0, -0.012, -0.012)), 0.046, 0.6, 1, 1.05), PAD), 1));
    jacket.push(FXU(tube(el, ha.clone().addScaledVector(fore, -0.03), [0.059, 0.062, 0.054, 0.046, 0.041]), 3));
    // gauntlet, fist and thumb
    dark.push(C(tube(ha.clone().addScaledVector(fore, -0.085), ha.clone().addScaledVector(fore, -0.02), [0.046, 0.049, 0.05], 10), BLK));
    dark.push(C(ball(ha, 0.05, 0.92, 0.82, 1.12), 0.03), C(ball(ha.clone().addScaledVector(fore, 0.03).add(V(0, -0.012, 0)), 0.042, 1.02, 0.7, 0.9), 0.05));
    dark.push(C(ball(ha.clone().add(V(-sg * 0.04, 0.004, 0.012)), 0.021, 1, 0.9, 1.5), 0.03), C(box(0.07, 0.014, 0.03, ha.x, ha.y + 0.037, ha.z + 0.012), 0.16));
    // thigh, knee, shin
    dark.push(C(ball(hp, 0.112, 1, 0.95, 1), PANT), FXU(C(tube(hp, kn, [0.11, 0.112, 0.102, 0.09, 0.08]), PANT), 3), C(ball(kn, 0.08), PANT));
    dark.push(FXM(C(ball(kn.clone().addScaledVector(out, 0.035).add(V(0, 0.01, 0.03)), 0.056, 0.55, 1.1, 1.1), 0.6), 1));
    dark.push(FXU(C(tube(kn, an, [0.076, 0.084, 0.078, 0.064, 0.054]), PANT), 3));
    // boot: shaft, shin plate, heel, foot, toe and sole
    const mid = kn.clone().lerp(an, 0.5);
    dark.push(C(tube(mid, an, [0.076, 0.071, 0.064], 10), BOOT), FXM(C(ball(mid.clone().lerp(an, 0.4).add(V(0, 0, 0.05)).addScaledVector(shinD, 0), 0.04, 0.9, 1.9, 0.5), 0.3), 1));
    dark.push(C(ball(an, 0.062), BOOT), C(ball(an.clone().addScaledVector(footD, -0.03).add(V(0, -0.04, 0)), 0.05, 0.95, 0.8, 1.1), BOOT));
    dark.push(C(tube(an.clone().add(V(0, -0.025, 0)), to, [0.056, 0.056, 0.05, 0.04], 10), BOOT), C(ball(to, 0.045, 1.05, 0.8, 1.2), BOOT));
    { const down = V(0, 0, 0).crossVectors(out, footD).multiplyScalar(sg).normalize();       // sole follows the foot
      const a = an.clone().addScaledVector(down, 0.078).addScaledVector(footD, -0.065), b = to.clone().addScaledVector(down, 0.042).addScaledVector(footD, 0.05);
      dark.push(C(span(new THREE.BoxGeometry(0.088, 1, 0.022), a, b), 0.008)); }
  }
  const tg = finLoft(torso), rest = merge(jacket);
  return { jacket: mergeGeometries([tg, rest]), dark: merge(dark), skin: merge(skin) };
}

// Planar UVs for a blade: u runs spine (0) -> edge (1) at each height (the extruded profile's width ends up on Z), v along the length.
function bladeUV(g) {
  const p = g.attributes.position, lo = new Map(), hi = new Map(), key = (y) => Math.round(y * 80);
  let y0 = 9, y1 = -9;
  for (let i = 0; i < p.count; i++) {
    const k = key(p.getY(i)), z = p.getZ(i);
    lo.set(k, Math.min(lo.has(k) ? lo.get(k) : 9, z)); hi.set(k, Math.max(hi.has(k) ? hi.get(k) : -9, z));
    y0 = Math.min(y0, p.getY(i)); y1 = Math.max(y1, p.getY(i));
  }
  g.userData.uvFn = (x, y, z) => { const k = key(y), a = lo.get(k), b = hi.get(k); return [b - a > 1e-4 ? (z - a) / (b - a) : 0.5, (y - y0) / Math.max(1e-4, y1 - y0)]; };
}

let RIDER = null;
export const MORPH = { punchL: 0, punchR: 1, kickL: 2, kickR: 3, runA: 4, runB: 5, tuck: 6, raiseL: 7, raiseR: 8, sprawl: 9 };
// Where the hand is for a set of morph weights (morphs blend linearly, so this is exact).
export const HAND_AT = (sg, punch, raise, out) => out.copy(HAND_REST[sg]).addScaledVector(_hd.subVectors(HAND_PUNCH[sg], HAND_REST[sg]), punch).addScaledVector(_hd.subVectors(HAND_RAISE[sg], HAND_REST[sg]), raise);
const _hd = V(0, 0, 0);

function riderGeo() {
  if (RIDER) return RIDER;
  const base = riderParts('ride');
  const poses = Object.keys(MORPH).map(riderParts);
  for (const k of ['jacket', 'dark', 'skin']) base[k].morphAttributes.position = poses.map((p) => p[k].attributes.position);

  // full-face helmet. The shell has a real eye port, so the face behind the tinted visor can be seen.
  const sc = (g) => g.scale(1, 1.03, 1.2);
  let shell = new THREE.SphereGeometry(0.139, 44, 22).toNonIndexed(); sc(shell);
  { const p = shell.attributes.position, keep = [];
    for (let i = 0; i < p.count; i += 3) {
      const cx = (p.getX(i) + p.getX(i + 1) + p.getX(i + 2)) / 3, cy = (p.getY(i) + p.getY(i + 1) + p.getY(i + 2)) / 3, cz = (p.getZ(i) + p.getZ(i + 1) + p.getZ(i + 2)) / 3;
      const port = cz > 0.094 && cy > 0.0 && cy < 0.06 && Math.abs(cx) < 0.108;
      const neckHole = cy < -0.118;
      if (!port && !neckHole) for (let k = 0; k < 3; k++) keep.push(p.getX(i + k), p.getY(i + k), p.getZ(i + k));
    }
    shell = new THREE.BufferGeometry(); shell.setAttribute('position', new THREE.Float32BufferAttribute(keep, 3)); shell.computeVertexNormals(); }
  const chin = new THREE.SphereGeometry(0.098, 14, 8); chin.scale(1.1, 0.5, 0.82); chin.translate(0, -0.074, 0.072);
  const vent = box(0.05, 0.012, 0.09, 0, 0.142, 0.03), ventL = box(0.012, 0.02, 0.05, 0.045, -0.07, 0.13), ventR = box(0.012, 0.02, 0.05, -0.045, -0.07, 0.13);
  const fin2 = profile([[-0.05, 0.1], [-0.19, 0.035], [-0.185, 0.0], [-0.04, 0.06]], 0.1, 0.008);
  const rim = new THREE.TorusGeometry(0.104, 0.012, 6, 22); rim.rotateX(Math.PI / 2); rim.scale(1, 1, 1.18); rim.translate(0, -0.118, 0.004);
  const helmet = merge([shell, chin, C(vent, 0.03), C(ventL, 0.03), C(ventR, 0.03), fin2, C(rim, 0.03)]);
  { // contrast stripe over the crown
    const hp = helmet.attributes.position, hc = helmet.attributes.color;
    for (let i = 0; i < hp.count; i += 3) {
      const cx = (hp.getX(i) + hp.getX(i + 1) + hp.getX(i + 2)) / 3, cy = (hp.getY(i) + hp.getY(i + 1) + hp.getY(i + 2)) / 3;
      if (hc.getX(i) > 0.9 && cy > -0.1 && cy < -0.066 && Math.abs(cx) < 0.2) for (let k = 0; k < 3; k++) hc.setXYZ(i + k, 0.07, 0.07, 0.08);
    }
  }
  const visor = new THREE.SphereGeometry(0.1415, 20, 8, Math.PI / 2 - 1.0, 2.0, 1.1, 0.5); sc(visor);
  { // tinted visor: lighter, bluer sky-reflecting band across the top fading to near-black at the chin
    const vp = visor.attributes.position, vc = new Float32Array(vp.count * 3);
    for (let i = 0; i < vp.count; i++) { const t = clamp01((vp.getY(i) + 0.012) / 0.075); vc[i * 3] = lerp(0.025, 0.2, t * t); vc[i * 3 + 1] = lerp(0.032, 0.27, t * t); vc[i * 3 + 2] = lerp(0.045, 0.36, t * t); }
    visor.setAttribute('color', new THREE.BufferAttribute(vc, 3));
  }
  // black helmet lining, merged into the face mesh with reversed winding (inside faces only) so it costs no draw call of its own
  const liner = new THREE.SphereGeometry(0.133, 16, 10).toNonIndexed(); sc(liner);
  { const lp = liner.attributes.position, ln = liner.attributes.normal;
    for (let i = 0; i < lp.count; i += 3) {
      const ax = lp.getX(i + 1), ay = lp.getY(i + 1), az = lp.getZ(i + 1);
      lp.setXYZ(i + 1, lp.getX(i + 2), lp.getY(i + 2), lp.getZ(i + 2)); lp.setXYZ(i + 2, ax, ay, az);
    }
    for (let i = 0; i < ln.count; i++) ln.setXYZ(i, -ln.getX(i), -ln.getY(i), -ln.getZ(i)); }
  // face: head, brow, nose and cheeks in skin tone; eyes are dark vertex colours
  const face = merge([
    C(liner, 0),
    C(ball(V(0, -0.005, 0.012), 0.112, 0.92, 1.08, 1.06), 1), C(ball(V(0, 0.0, 0.128), 0.017, 0.8, 1.5, 1.0), 0.94),
    C(ball(V(0, 0.046, 0.108), 0.06, 1.3, 0.3, 0.5), 0.9), C(ball(V(0.04, -0.012, 0.1), 0.03, 1, 0.8, 0.6), 0.97), C(ball(V(-0.04, -0.012, 0.1), 0.03, 1, 0.8, 0.6), 0.97),
    C(ball(V(0.037, 0.022, 0.1185), 0.0135, 1.5, 0.75, 0.5), 1.25, 1.25, 1.22), C(ball(V(-0.037, 0.022, 0.1185), 0.0135, 1.5, 0.75, 0.5), 1.25, 1.25, 1.22),
    C(ball(V(0.037, 0.022, 0.1238), 0.0072, 1, 1, 0.5), 0.02, 0.015, 0.012), C(ball(V(-0.037, 0.022, 0.1238), 0.0072, 1, 1, 0.5), 0.02, 0.015, 0.012),
    C(box(0.036, 0.006, 0.01, 0.038, 0.04, 0.113, 0, 0, -0.12), 0.12, 0.08, 0.06), C(box(0.036, 0.006, 0.01, -0.038, 0.04, 0.113, 0, 0, 0.12), 0.12, 0.08, 0.06),
  ]);

  // weapons: origin at the grip, business end along +Y
  const W = {};
  { const pts = [[0.0, -0.065], [0.024, -0.06], [0.026, -0.045], [0.015, -0.03], [0.0145, 0.2], [0.019, 0.36], [0.032, 0.56], [0.034, 0.74], [0.03, 0.79], [0.0, 0.805]].map((p) => new THREE.Vector2(p[0], p[1]));
    const g = fin(C(new THREE.LatheGeometry(pts, 12), 0.95, 0.88, 0.8), true), p = g.attributes.position, c = g.attributes.color;
    for (let i = 0; i < p.count; i++) if (p.getY(i) < 0.2) c.setXYZ(i, 0.05, 0.05, 0.055);       // grip tape
    W.bat = g; }
  { const parts = [];
    for (let k = 0; k < 12; k++) { const l = new THREE.TorusGeometry(0.03, 0.0095, 5, 8); l.scale(1, 1.35, 1); l.rotateY(k % 2 ? Math.PI / 2 : 0); l.translate(0, 0.02 + k * 0.086, 0); l.userData.uvFn = (x, y, z, u, v) => [v, u + k * 0.37]; parts.push(C(l, 0.8, 0.82, 0.86)); }
    W.chain = merge(parts, true); }
  { const blade = profile([[-0.012, 0.11], [0.02, 0.11], [0.03, 0.3], [0.05, 0.5], [0.046, 0.58], [0.0, 0.64], [-0.02, 0.6], [-0.014, 0.3]], 0.006, 0.0025, { crease: 0.4 });
    bladeUV(blade);
    W.machete = merge([C(blade, 0.9, 0.92, 0.96), C(box(0.026, 0.14, 0.034, 0, 0.035, 0.002), 0.05, 0.035, 0.025), C(box(0.03, 0.014, 0.05, 0, 0.108, 0.004), 0.3, 0.26, 0.16)], true); }
  { const pts = []; const N = 14;
    for (let i = 0; i <= N; i++) { const f = i / N, y = 0.15 + f * 0.74; pts.push([0.016 - 0.05 * f * f - (i === N ? 0.012 : 0), y]); }
    for (let i = N; i >= 0; i--) { const f = i / N, y = 0.15 + f * 0.74 - (i === N ? 0.03 : 0); pts.push([-0.014 - 0.05 * f * f, y]); }
    const blade = profile(pts, 0.007, 0.003, { crease: 0.4 });
    const grip = new THREE.CylinderGeometry(0.0155, 0.017, 0.27, 8); grip.scale(1, 1, 1.3); grip.translate(0, 0.0, 0);
    const guard = new THREE.CylinderGeometry(0.04, 0.04, 0.008, 14); guard.translate(0, 0.142, 0);
    const pommel = new THREE.CylinderGeometry(0.018, 0.016, 0.02, 8); pommel.translate(0, -0.143, 0);
    bladeUV(blade);
    W.katana = merge([C(blade, 0.95, 0.96, 1), C(grip, 0.03, 0.03, 0.035), C(guard, 0.6, 0.5, 0.24), C(pommel, 0.6, 0.5, 0.24)], true); }
  { const g = new THREE.CylinderGeometry(0.019, 0.019, 0.62, 10); g.translate(0, 0.25, 0);
    const h = new THREE.CylinderGeometry(0.014, 0.014, 0.11, 8); h.rotateZ(Math.PI / 2); h.translate(0.05, 0.08, 0);
    W.baton = merge([C(g, 0.03), C(h, 0.03)]); }
  RIDER = { jacket: base.jacket, dark: base.dark, skin: base.skin, helmet, visor, face, weapons: W };
  return RIDER;
}

// ------------------------------------------------------------- materials
const SH = {};
function dropShared() {
  for (const k of Object.keys(SH)) { const v = SH[k]; if (v && v.dispose) v.dispose(); delete SH[k]; }
  for (const m of CARPAINT) m.dispose();
  CARPAINT.length = 0;
  for (const k of Object.keys(GEO_CACHE)) { GEO_CACHE[k].dispose(); delete GEO_CACHE[k]; }
}
const GEO_CACHE = {};

// --- shader patches. Everything rides on the aFx vertex attribute (see fin), so none of this costs a draw call.
const FX_VERT = (sh) => {
  sh.vertexShader = 'attribute vec3 aFx;\nvarying vec3 vFx;\nvarying vec3 vObj;\nvarying vec3 vObjN;\n' +
    sh.vertexShader.replace('#include <morphtarget_vertex>', '#include <morphtarget_vertex>\n vFx = aFx; vObj = transformed; vObjN = objectNormal;');
};
const BUMP_FN = `
vec3 rrBump(vec3 n, float h, float s) {      // derivative bump: perturb the normal from a procedural height, no tangents needed
  vec3 sx = normalize(dFdx(-vViewPosition)), sy = normalize(dFdy(-vViewPosition));
  vec3 r1 = cross(sy, n), r2 = cross(n, sx);
  float det = dot(sx, r1);
  vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * s;
  return normalize(abs(det) * n - g);
}`;
// Polished metal (mode 2: roughness from aFx.x, metalness 0.95) on any vertex-coloured material; tyres (mode 1) get a matte
// sidewall and, with `tread`, a procedural chevron tread bump on the crown.
function makeFx(tread) {
  return function (sh) {
    FX_VERT(sh);
    sh.fragmentShader = 'varying vec3 vFx;\nvarying vec3 vObj;\nvarying vec3 vObjN;\n' + sh.fragmentShader
      .replace('void main() {', (tread ? BUMP_FN : '') + '\nvoid main() {')
      .replace('#include <metalnessmap_fragment>', `#include <metalnessmap_fragment>
        float rrH = 0.0;
        if (vFx.z > 1.5 && vFx.z < 2.5) { roughnessFactor = max(vFx.x, 0.03); metalnessFactor = 0.95; }
        else if (vFx.z > 0.5 && vFx.z < 1.5) {
          float ang = vFx.y * 6.2831853, cr = cos(ang), lat = sin(ang), crown = smoothstep(0.5, 0.78, cr);
          roughnessFactor = mix(0.9, 0.74, crown);
          ${tread ? `
          float f = fract(vFx.x * 96.0 + abs(lat) * 2.2 + (lat > 0.0 ? 0.5 : 0.0));
          float blk = smoothstep(0.0, 0.14, f) * (1.0 - smoothstep(0.8, 0.94, f)), rib = smoothstep(0.03, 0.1, abs(lat));
          float sipe = smoothstep(0.0, 0.05, abs(fract(vFx.x * 192.0 + lat * 4.0) - 0.5) * 2.0 - 0.1);
          rrH = crown * blk * rib * (0.7 + 0.3 * sipe);
          diffuseColor.rgb *= mix(1.0, 0.7 + 0.5 * rrH, crown);` : ''}
        }`)
      .replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
        ${tread ? 'normal = rrBump(normal, rrH, 1.3 * (1.0 - smoothstep(4.0, 11.0, length(vViewPosition))));' : ''}`);
  };
}
// Rider leathers (High/Ultra): triplanar pebble grain as bump + roughness, panel seams with stitching, matte armour pads.
// Modes in aFx.z: 0 plain leather, 1 matte pad, 2 torso (seams on the loft's ring grid), 3 limb (long seam + ring seam).
function leatherPatch(sh) {
  FX_VERT(sh);
  sh.uniforms.uPebble = { value: SH.pebble };
  sh.fragmentShader = 'uniform sampler2D uPebble;\nvarying vec3 vFx;\nvarying vec3 vObj;\nvarying vec3 vObjN;\n' + sh.fragmentShader
    .replace('void main() {', BUMP_FN + `
    float rrPeb(vec3 p, vec3 n) {
      vec3 w = pow(abs(n), vec3(3.0)); w /= (w.x + w.y + w.z + 1e-4);
      return texture2D(uPebble, p.yz).r * w.x + texture2D(uPebble, p.xz).r * w.y + texture2D(uPebble, p.xy).r * w.z;
    }
    void main() {`)
    .replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>
      float rrM = vFx.z, peb = rrPeb(vObj * 18.0, normalize(vObjN));
      float rrH = 0.0;
      if (rrM > 0.5 && rrM < 1.5) { roughnessFactor = 0.86; rrH = 0.18 * peb; diffuseColor.rgb *= 0.9 + 0.2 * peb; }
      else {
        roughnessFactor = clamp(roughnessFactor + (peb - 0.5) * 0.24, 0.18, 1.0); rrH = peb; diffuseColor.rgb *= 0.9 + 0.18 * peb;
        if (rrM > 1.5) {
          vec2 q = vFx.xy; float dm, along;
          if (rrM < 2.5) {
            float du = min(min(min(abs(q.x - 0.25), abs(q.x - 0.14)), min(abs(q.x - 0.36), abs(q.x - 0.5))), min(min(abs(q.x - 0.75), q.x), 1.0 - q.x)) * 0.95;
            float dv = min(abs(q.y - 0.27), abs(q.y - 0.62)) * 0.72;
            if (du < dv) { dm = du; along = q.y * 0.72; } else { dm = dv; along = q.x * 0.95; }
          } else {
            float du = min(min(q.x, 1.0 - q.x), abs(q.x - 0.5)) * 0.44, dv = abs(q.y - 0.5) * 0.28;
            if (du < dv) { dm = du; along = q.y * 0.28; } else { dm = dv; along = q.x * 0.44; }
          }
          float seam = 1.0 - smoothstep(0.0012, 0.0038, dm);
          float stitch = (1.0 - smoothstep(0.0006, 0.0014, abs(dm - 0.0068))) * step(0.5, fract(along / 0.0075));
          diffuseColor.rgb = diffuseColor.rgb * (1.0 - 0.5 * seam) + stitch * vec3(0.07);
          rrH = rrH - 1.1 * seam + 0.6 * stitch;
        }
      }`)
    .replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
      normal = rrBump(normal, rrH, 0.5 * (1.0 - smoothstep(5.0, 13.0, length(vViewPosition))));`);
}
const keyed = (m, k) => { m.customProgramCacheKey = () => k; return m; };

function shared() {
  if (SH.dark) return SH;
  const std = (o) => new THREE.MeshStandardMaterial(o);
  if (HI) SH.pebble = TX.leatherPebble(128);
  SH.dark = keyed(std({ vertexColors: true, roughness: 0.6, metalness: 0.15 }), 'rrdark' + HI);
  SH.dark.onBeforeCompile = makeFx(HI);
  SH.chrome = keyed(std({ vertexColors: true, roughness: 0.3, metalness: 1 }), 'rrfx0');
  SH.chrome.onBeforeCompile = makeFx(false);
  SH.rim = std({ color: 0x1a1b1e, roughness: 0.32, metalness: 0.9 });
  SH.glass = HI ? new THREE.MeshPhysicalMaterial({ color: 0x0a0d12, roughness: 0.04, metalness: 0.3, transparent: true, opacity: 0.6, clearcoat: 1 })
    : std({ color: 0x0a0d12, roughness: 0.05, metalness: 0.3, transparent: true, opacity: 0.6 });
  SH.leather = std({ vertexColors: true, roughness: 0.5, metalness: 0.1 });
  if (HI) { SH.leather.onBeforeCompile = leatherPatch; keyed(SH.leather, 'rrleather'); }
  SH.woodTex = TX.woodGrain(); SH.steelTex = TX.brushedSteel();
  SH.steel = std({ vertexColors: true, map: SH.steelTex, roughness: 0.3, metalness: 0.95 });
  SH.wood = std({ vertexColors: true, map: SH.woodTex, roughness: 0.62, metalness: 0 });
  SH.baton = std({ vertexColors: true, roughness: 0.5, metalness: 0.2 });
  SH.visor = HI ? new THREE.MeshPhysicalMaterial({ vertexColors: true, roughness: 0.05, metalness: 0.2, transparent: true, opacity: 0.58, clearcoat: 1, clearcoatRoughness: 0.03, depthWrite: false })
    : std({ vertexColors: true, roughness: 0.06, metalness: 0.2, transparent: true, opacity: 0.58, depthWrite: false });
  SH.head = new THREE.MeshBasicMaterial({ color: 0xffffff });
  SH.carTail = new THREE.MeshBasicMaterial({ color: 0xffffff });
  SH.carDark = keyed(std({ vertexColors: true, roughness: 0.6, metalness: 0.25 }), 'rrfx0');
  SH.carDark.onBeforeCompile = makeFx(false);
  SH.carGlass = HI ? new THREE.MeshPhysicalMaterial({ color: 0x06080c, roughness: 0.03, metalness: 0.6, clearcoat: 1 }) : std({ color: 0x06080c, roughness: 0.05, metalness: 0.6 });
  SH.blobTex = TX.blobShadow(); SH.glowTex = TX.glowTexture();
  SH.blob = new THREE.MeshBasicMaterial({ map: SH.blobTex, transparent: true, depthWrite: false, opacity: 0.6, color: 0x000000, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3 });
  SH.beam = new THREE.MeshBasicMaterial({ map: SH.glowTex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false, vertexColors: true, side: THREE.DoubleSide, forceSinglePass: true, color: new THREE.Color(0.3, 0.27, 0.2), polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 });
  SH.plane = new THREE.PlaneGeometry(1, 1); SH.plane.rotateX(-Math.PI / 2);
  { // placement of the back patch: lying on the rider's back, reading left-to-right from behind
    const J = riderJoints('ride'), spine = J.chest.clone().sub(J.hip).normalize(), back = V(0, spine.z, -spine.y);
    SH.patchGeo = new THREE.PlaneGeometry(0.3, 0.3);
    SH.patchPos = J.hip.clone().lerp(J.chest, 0.5).addScaledVector(back, 0.156);
    SH.patchQuat = new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(V(-1, 0, 0), spine, back));
    // the same patch when the rider is tucked in behind the screen
    const K = riderJoints('tuck'), sp2 = K.chest.clone().sub(K.hip).normalize(), bk2 = V(0, sp2.z, -sp2.y);
    SH.patchPosT = K.hip.clone().lerp(K.chest, 0.5).addScaledVector(bk2, 0.156);
    SH.patchQuatT = new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(V(-1, 0, 0), sp2, bk2));
  }
  return SH;
}
export function setNight(night, wet = false) {
  const S = shared();
  if (night) { S.head.color.setRGB(5, 4.6, 3.6); S.carTail.color.setRGB(3.2, 0.14, 0.06); }
  else { S.head.color.setRGB(2.2, 2.1, 1.85); S.carTail.color.setRGB(1.1, 0.06, 0.03); }
  S.blob.opacity = (night ? 0.42 : 0.6) * (wet ? 0.85 : 1);
  S.beam.color.setRGB(0.3, 0.27, 0.2).multiplyScalar(wet ? 1.35 : 1);
}

// Soft contact shadow as ONE draw call: a wide penumbra, a tight dark core and a spot under each tyre, all quads in a single geometry
// that share the blob texture. Quads are [centreX, centreZ, halfX, halfZ].
function quadsGeo(key, quads, build) {
  if (GEO_CACHE[key]) return GEO_CACHE[key];
  const pos = [], uv = [], col = [], idx = [];
  for (const q of quads) {
    const o = pos.length / 3, c = q[4] === undefined ? [1, 1, 1] : q[4], y = q[5] || 0;
    pos.push(q[0] - q[2], y, q[1] - q[3], q[0] + q[2], y, q[1] - q[3], q[0] + q[2], y, q[1] + q[3], q[0] - q[2], y, q[1] + q[3]);
    uv.push(0, 0, 1, 0, 1, 1, 0, 1); for (let k = 0; k < 4; k++) col.push(c[0], c[1], c[2]);
    idx.push(o, o + 2, o + 1, o, o + 3, o + 2);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  if (build) g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  g.setIndex(idx);
  return (GEO_CACHE[key] = g);
}
function contactGeo(key, quads) { return quadsGeo('contact' + key, quads, false); }

// Headlight pool on the road (always), a faint volumetric shaft in front of the lamp (Medium+), and on wet roads the taillight's
// red reflection streak behind. One additive mesh per vehicle; the colours fade each part out.
function beamGeo(kind, wet, L = 1.0, lampY = 0.8, hw = 0.2, tail = true) {
  const key = `beam${kind}${wet && tail ? 'w' : wet ? 'v' : ''}${MID ? 'm' : ''}${L}_${lampY}`;
  if (GEO_CACHE[key]) return GEO_CACHE[key];
  const car = kind === 'car', pool = car ? [0, L + 11, 4.5, 13] : [0, 11, 3.5, 11], g = wet ? 1.5 : 1;
  const quads = [[pool[0], pool[1], pool[2], pool[3], [g, g, g], 0.05]];
  if (wet && tail) quads.push([0, car ? -L - 4.5 : -3.4, car ? 0.8 : 0.45, car ? 5 : 3.4, [2.2, 0.14, 0.07], 0.055]);   // the player's own streak would sit right under the chase camera
  const geo = quadsGeo(key + 'q', quads, true), cl = geo.clone();
  if (MID) {   // pyramid shaft: bright at the lamp, black at the far end (additive blending, so black = nothing)
    const z0 = L + 0.05, z1 = L + (car ? 22 : 18), ax = hw, w = car ? 3.6 : 2.6, top = car ? 2.4 : 2.0, k = wet ? 0.8 : 0.5;
    const V4 = [[0, lampY, z0, k, k * 0.92, k * 0.75], [-w, 0.06, z1, 0, 0, 0], [w, 0.06, z1, 0, 0, 0], [0, top, z1, 0, 0, 0]];
    const faces = [[0, 1, 2], [0, 1, 3], [0, 3, 2]];
    const pos = Array.from(cl.attributes.position.array), uv = Array.from(cl.attributes.uv.array), col = Array.from(cl.attributes.color.array), idx = Array.from(cl.index.array), o = pos.length / 3;
    for (const v of V4) { pos.push(v[0], v[1], v[2]); uv.push(0.5, 0.5); col.push(v[3], v[4], v[5]); }
    for (const f of faces) idx.push(o + f[0], o + f[1], o + f[2]);
    cl.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); cl.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); cl.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); cl.setIndex(idx);
  }
  return (GEO_CACHE[key] = cl);
}

function paintMat(color, metal = 0.5) {
  if (HI) return new THREE.MeshPhysicalMaterial({ color, vertexColors: true, metalness: metal, roughness: 0.4, clearcoat: 1, clearcoatRoughness: 0.08 });
  return new THREE.MeshStandardMaterial({ color, vertexColors: true, metalness: metal * 0.85, roughness: 0.34 });
}

export function makeBiker(o, night, wet = false) {
  const G = bikeGeo(), R = riderGeo(), S = shared();
  const root = new THREE.Group(), tilt = new THREE.Group(); root.add(tilt);
  const mats = [];
  const paint = paintMat(o.color); mats.push(paint);
  const mesh = (g, m, shadow = true) => { const x = new THREE.Mesh(g, m); x.castShadow = shadow; tilt.add(x); return x; };
  mesh(G.paint, paint); mesh(G.dark, S.dark); mesh(G.chrome, S.chrome); mesh(G.glass, S.glass, false); mesh(G.head, S.head, false);
  const tailMat = new THREE.MeshBasicMaterial({ color: 0xffffff }); mats.push(tailMat);
  tailMat.color.setRGB(night ? 3 : 1.1, 0.08, 0.04);
  mesh(G.tail, tailMat, false);
  const rimF = mesh(G.rim, S.rim, false), rimR = mesh(G.rim, S.rim, false);
  rimF.position.set(0, 0.311, 0.74); rimR.position.set(0, 0.32, -0.68); rimR.scale.set(1.25, 0.98, 0.98);

  // rider -> body (animated offsets) -> fig (this rider's build) -> meshes
  const rider = new THREE.Group(), body = new THREE.Group(), fig = new THREE.Group(); rider.add(body); body.add(fig); tilt.add(rider);
  const bw = o.build ? o.build[0] : 1, bh = o.build ? o.build[1] : 1;
  fig.scale.set(bw, bh, lerp(1, bw, 0.6)); fig.position.set(0, -0.9 * (bh - 1), 0.34 * (lerp(1, bw, 0.6) - 1));
  const jacketMat = new THREE.MeshStandardMaterial({ color: o.jacket || o.color, vertexColors: true, roughness: 0.5, metalness: 0.08 });
  if (HI) { jacketMat.onBeforeCompile = leatherPatch; keyed(jacketMat, 'rrleather'); }
  const helmetMat = HI ? new THREE.MeshPhysicalMaterial({ color: o.helmet, vertexColors: true, roughness: 0.2, metalness: 0.15, clearcoat: 1, clearcoatRoughness: 0.05 })
    : new THREE.MeshStandardMaterial({ color: o.helmet, vertexColors: true, roughness: 0.26, metalness: 0.15 });
  const skinMat = new THREE.MeshStandardMaterial({ color: o.skin || '#c99672', vertexColors: true, roughness: 0.62, metalness: 0 });
  mats.push(jacketMat, helmetMat, skinMat);
  const jacket = new THREE.Mesh(R.jacket, jacketMat), dark = new THREE.Mesh(R.dark, S.leather), skin = new THREE.Mesh(R.skin, skinMat);
  const helmet = new THREE.Group(), shell = new THREE.Mesh(R.helmet, helmetMat);
  const visor = new THREE.Mesh(R.visor, S.visor); visor.renderOrder = 3;
  helmet.add(shell, new THREE.Mesh(R.face, skinMat), visor);
  jacket.castShadow = dark.castShadow = shell.castShadow = true;
  jacket.frustumCulled = dark.frustumCulled = skin.frustumCulled = false;
  helmet.position.copy(HEAD_RIDE); helmet.rotation.x = 0.16;
  fig.add(jacket, dark, skin, helmet);
  const weapon = new THREE.Mesh(R.weapons.bat, S.wood); weapon.visible = false; weapon.castShadow = true; weapon.frustumCulled = false; fig.add(weapon);
  // name and race number across the back of the leathers
  const jc = new THREE.Color(o.jacket || o.color), lum = jc.r * 0.3 + jc.g * 0.6 + jc.b * 0.1;
  const patchTex = TX.backPatch(o.isCop ? 'POLICE' : (o.name || ''), o.isCop ? '' : (o.number || ''), lum > 0.25 ? '#101114' : '#f4f4f4');
  const patchMat = new THREE.MeshStandardMaterial({ map: patchTex, alphaTest: 0.4, roughness: 0.6, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
  mats.push(patchMat, patchTex);
  const patch = new THREE.Mesh(S.patchGeo, patchMat); patch.position.copy(S.patchPos); patch.quaternion.copy(S.patchQuat); patch.scale.setScalar(0.86); fig.add(patch);

  const blob = new THREE.Mesh(contactGeo('bike', [[0, 0, 0.6, 1.5], [0, 0.05, 0.3, 1.1], [0, 0.74, 0.2, 0.34], [0, -0.68, 0.22, 0.36]]), S.blob); blob.position.y = 0.03; blob.renderOrder = 1; root.add(blob);
  let beam = null;
  if (night) { beam = new THREE.Mesh(beamGeo('bike', wet, 1.0, 0.8, 0.2, !o.isPlayer), S.beam); beam.position.y = 0; beam.renderOrder = 2; root.add(beam); }

  let cop = null;
  if (o.isCop) {
    const mk = (hex, x) => { const m = new THREE.MeshBasicMaterial({ color: hex }); mats.push(m); const b = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.07, 0.12), m); b.position.set(x, 1.09, -1.0); tilt.add(b); return m; };
    const g = new THREE.MeshBasicMaterial({ map: S.glowTex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false }); mats.push(g);
    const pool = new THREE.Mesh(S.plane, g); pool.scale.set(9, 1, 9); pool.position.set(0, 0.06, -0.5); pool.renderOrder = 2; root.add(pool);
    cop = { red: mk(0xff0000, 0.09), blue: mk(0x0030ff, -0.09), pool: g };
  }
  const casters = []; root.traverse((x) => { if (x.isMesh && x.castShadow) casters.push(x); });
  return { root, tilt, rider, body, fig, jacket, dark, skin, morphs: [jacket, dark, skin], helmet, weapon, patch, rimF, rimR, tailMat, blob, beam, cop, mats, night, casters, shadowOn: true, paint };
}

export function setWeaponMesh(model, kind) {
  const R = riderGeo(), S = shared();
  model.weapon.visible = !!kind; model.weaponKind = kind || null;
  if (!kind) return;
  model.weapon.geometry = R.weapons[kind] || R.weapons.bat;
  model.weapon.material = kind === 'bat' ? S.wood : kind === 'baton' ? S.baton : S.steel;
}
// Patch on the rider's back follows the tuck.
export function setPatch(model, tuck) {
  const S = shared();
  model.patch.position.lerpVectors(S.patchPos, S.patchPosT, tuck); model.patch.quaternion.slerpQuaternions(S.patchQuat, S.patchQuatT, tuck);
}

export function disposeBiker(model) {
  for (const m of model.mats) m.dispose();
  if (model.rider.parent) model.rider.parent.remove(model.rider);
  if (model.root.parent) model.root.parent.remove(model.root);
}

// ------------------------------------------------------------------ cars
// low: body profile up to the belt line; cab: [z0 belt, z0 roof, z1 roof, z1 belt, belt y, roof y]
const CAR_TYPES = {
  sedan: { L: 2.3, W: 0.92, wid: 1.82, wheelR: 0.33, wheels: [1.42, -1.38], lightY: [0.68, 0.8],
    low: [[2.28, 0.3], [2.3, 0.6], [2.08, 0.78], [0.95, 0.9], [0.9, 0.93], [-1.55, 0.93], [-1.62, 0.98], [-2.22, 0.94], [-2.3, 0.6], [-2.26, 0.3]], cab: [0.94, 0.32, -0.88, -1.64, 0.92, 1.42] },
  hatch: { L: 2.0, W: 0.9, wid: 1.76, wheelR: 0.32, wheels: [1.25, -1.25], lightY: [0.7, 0.84],
    low: [[1.98, 0.3], [2.0, 0.62], [1.78, 0.82], [0.92, 0.93], [-1.92, 0.95], [-2.0, 0.62], [-1.96, 0.3]], cab: [0.92, 0.4, -1.5, -1.93, 0.93, 1.47] },
  suv: { L: 2.35, W: 0.99, wid: 1.96, wheelR: 0.39, wheels: [1.45, -1.45], lightY: [0.88, 0.98],
    low: [[2.3, 0.38], [2.34, 0.86], [2.12, 1.03], [1.0, 1.1], [-2.28, 1.1], [-2.32, 0.38]], cab: [1.0, 0.56, -2.02, -2.27, 1.08, 1.74] },
  pickup: { L: 2.55, W: 0.98, wid: 1.94, wheelR: 0.38, wheels: [1.55, -1.6], lightY: [0.86, 0.92], bed: true,
    low: [[2.4, 0.4], [2.45, 0.86], [2.2, 1.0], [1.2, 1.08], [-2.5, 1.08], [-2.55, 0.4]], cab: [1.2, 0.82, -0.3, -0.44, 1.06, 1.72] },
  van: { L: 2.35, W: 0.98, wid: 1.94, wheelR: 0.36, wheels: [1.5, -1.5], lightY: [0.82, 1.0], panel: true,
    low: [[2.2, 0.35], [2.3, 0.9], [2.05, 1.22], [-2.32, 1.22], [-2.35, 0.35]], cab: [2.04, 1.58, -2.26, -2.33, 1.2, 1.98] },
  truck: { L: 4.2, W: 1.25, wid: 2.4, wheelR: 0.5, wheels: [3.2, -2.3, -3.3], lightY: [0.95, 0.85], box: true,
    low: [[3.95, 0.55], [3.98, 1.45], [2.6, 1.45], [2.6, 0.55]], cab: [3.95, 3.84, 2.7, 2.66, 1.44, 2.5] },
};
const CAR_COLORS = [0xe8e8ea, 0xb9bcc2, 0x101113, 0x3a3d42, 0x1c3f7a, 0x8b1a1a, 0x25503a, 0xc8a24a, 0x5a6b7a, 0xf2f2ee];
const CARGEO = {}, CARPAINT = [];

function carGeo(type) {
  if (CARGEO[type]) return CARGEO[type];
  const d = CAR_TYPES[type], paint = [], dark = [], glass = [], head = [], tail = [];
  const [z0b, z0t, z1t, z1b, yb, yt] = d.cab, hwB = d.wid * 0.45, hwT = hwB * 0.86;
  const tum = (y) => lerp(1, 0.86, smoothstep(yb, yt, y));
  paint.push(profile(d.low, d.wid, 0.09, { crease: 0.5 }));
  glass.push(profile([[z0b, yb - 0.02], [z0t, yt - 0.05], [z1t, yt - 0.05], [z1b, yb - 0.02]], hwB * 2, 0.03, { taper: (z, y) => tum(y) }));
  paint.push(profile([[z0t + 0.05, yt - 0.075], [z0t - 0.06, yt], [z1t + 0.06, yt], [z1t - 0.05, yt - 0.075]], hwT * 2 + 0.05, 0.03));
  for (const s of [1, -1]) {
    paint.push(limb(V(s * (hwB - 0.02), yb - 0.02, z0b), V(s * (hwT - 0.01), yt - 0.04, z0t), 0.045, 0.04, 6));
    paint.push(limb(V(s * (hwB - 0.02), yb - 0.02, z1b), V(s * (hwT - 0.01), yt - 0.04, z1t), 0.05, 0.045, 6));
    if (z0t - z1t > 1.4) { const zm = (z0t + z1t) / 2 + 0.1; paint.push(limb(V(s * (hwB + 0.005), yb - 0.02, zm), V(s * (hwT + 0.012), yt - 0.04, zm), 0.04, 0.04, 6)); }
    paint.push(box(0.16, 0.1, 0.07, s * (hwB + 0.13), yb + 0.1, z0b - 0.12));
    dark.push(POL(C(box(0.135, 0.078, 0.008, s * (hwB + 0.13), yb + 0.1, z0b - 0.158), 0.05, 0.055, 0.07), 0.05));         // mirror glass
    dark.push(C(limb(V(s * (hwB - 0.02), yb + 0.03, z0b - 0.04), V(s * (hwB + 0.07), yb + 0.09, z0b - 0.12), 0.012, 0.011, 5), 0.02));
  }
  if (d.panel) paint.push(box(hwB * 2 + 0.03, yt - yb - 0.1, 2.3, 0, (yb + yt) / 2 - 0.02, -1.1));
  if (!d.box) for (const s of [1, -1]) {
    const y0s = d.low[0][1] + 0.16, zs = [z0b - 0.12, (z0t + z1t) / 2 + 0.1, Math.max(z1b + 0.1, z1t - 0.1)];
    for (const z of zs) dark.push(C(box(0.012, yb - y0s - 0.06, 0.02, s * (d.wid / 2 + 0.001), (yb + y0s) / 2, z), 0.02));
    for (const z of [zs[0] - 0.75, zs[1] - 0.8]) dark.push(C(box(0.014, 0.025, 0.13, s * (d.wid / 2 + 0.004), yb - 0.13, z), 0.6));
    dark.push(C(box(0.012, 0.012, zs[0] - zs[2], s * (d.wid / 2 + 0.001), y0s + 0.05, (zs[0] + zs[2]) / 2), 0.02));
    dark.push(POL(C(box(0.01, 0.016, zs[0] - zs[2] - 0.1, s * (d.wid / 2 + 0.003), yb - 0.03, (zs[0] + zs[2]) / 2), 0.86, 0.87, 0.9), 0.14));    // chrome belt trim
    for (const z of zs.slice(0, 2)) dark.push(POL(C(box(0.02, 0.014, 0.1, s * (d.wid / 2 + 0.008), yb - 0.15, z - 0.12), 0.8, 0.82, 0.86), 0.18));  // door handles
  }
  if (d.bed) dark.push(C(box(d.wid - 0.22, 0.04, 1.9, 0, 1.09, -1.45), 0.03));
  const zF = d.low.reduce((a, p) => Math.max(a, p[0]), -9), zR = d.box ? -4.1 : d.low.reduce((a, p) => Math.min(a, p[0]), 9), y0 = d.low[0][1];
  if (d.box) {
    paint.push(C(box(2.44, 2.9, 6.3, 0, 2.2, -0.95), 0.95));
    dark.push(C(box(1.1, 0.5, 6.4, 0, 0.72, -0.9), 0.03), C(box(2.3, 0.12, 0.12, 0, 0.55, -4.05), 0.5, 0.05, 0.04));
    for (const z of [-0.9]) dark.push(C(box(2.47, 0.06, 6.34, 0, 0.78, z), 0.2));
  }
  // bumpers, grille, plates, underside
  dark.push(C(box(d.wid * 0.94, 0.2, zF - zR - 0.14, 0, y0 + 0.02, (zF + zR) / 2), 0.02));
  dark.push(C(box(d.wid * 0.99, 0.17, 0.12, 0, y0 + 0.1, zF - 0.02), 0.035), C(box(d.wid * 0.99, 0.17, 0.12, 0, y0 + 0.1, zR + 0.02), 0.035));
  dark.push(C(box(d.wid * 0.5, 0.15, 0.04, 0, d.lightY[0] - 0.02, zF + 0.005), 0.015));
  for (let k = 0; k < 4; k++) dark.push(POL(C(box(d.wid * 0.44, 0.011, 0.014, 0, d.lightY[0] - 0.075 + k * 0.045, zF + 0.03), 0.82, 0.84, 0.88), 0.16));      // grille slats
  dark.push(POL(C(box(d.wid * 0.5, 0.014, 0.02, 0, d.lightY[0] + 0.07, zF + 0.028), 0.85, 0.86, 0.9), 0.12), POL(C(box(d.wid * 0.5, 0.014, 0.02, 0, d.lightY[0] - 0.115, zF + 0.028), 0.85, 0.86, 0.9), 0.12));
  dark.push(C(box(d.wid * 0.62, 0.055, 0.03, 0, y0 + 0.06, zF + 0.04), 0.01));                                                      // lower intake
  dark.push(POL(C(box(d.wid * 0.74, 0.018, 0.03, 0, y0 + 0.165, zF + 0.045), 0.86, 0.87, 0.9), 0.14), POL(C(box(d.wid * 0.7, 0.018, 0.03, 0, y0 + 0.165, zR - 0.045), 0.86, 0.87, 0.9), 0.14));  // chrome bumper strips
  dark.push(C(box(0.46, 0.12, 0.02, 0, y0 + 0.13, zF + 0.05), 0.85), C(box(0.46, 0.12, 0.02, 0, d.box ? 0.9 : y0 + 0.3, zR - 0.05), 0.85));
  for (const z of d.wheels) for (const s of [1, -1]) {
    const x = s * (d.wid / 2 - 0.12);
    dark.push(C(disc(d.wheelR, 0.25, x, d.wheelR, z, 20), 0.016));
    dark.push(C(disc(d.wheelR * 0.62, 0.02, x + s * 0.125, d.wheelR, z, 14), 0.5, 0.52, 0.55));
    dark.push(C(disc(d.wheelR + 0.07, 0.03, s * (d.wid / 2 - 0.005), d.wheelR + 0.02, z, 20), 0.012));
    { const lip = new THREE.TorusGeometry(d.wheelR + 0.075, 0.016, 5, 22); lip.rotateY(Math.PI / 2); lip.translate(s * (d.wid / 2 + 0.002), d.wheelR + 0.02, z); dark.push(C(lip, 0.05)); }   // arch lip catches the light, so the well reads as recessed
  }
  for (const s of [1, -1]) {
    head.push(box(0.36, 0.1, 0.06, s * (d.wid / 2 - 0.33), d.lightY[0], zF - 0.02));
    dark.push(C(box(0.44, 0.15, 0.05, s * (d.wid / 2 - 0.33), d.lightY[0], zF - 0.04), 0.02));                                           // bezel
    dark.push(POL(C(box(0.3, 0.012, 0.012, s * (d.wid / 2 - 0.34), d.lightY[0] - 0.06, zF + 0.012), 0.9, 0.9, 0.92), 0.1));
    tail.push(box(0.32, 0.09, 0.06, s * (d.wid / 2 - (d.box ? 0.5 : 0.3)), d.lightY[1], zR + 0.018));
    dark.push(C(box(0.4, 0.14, 0.05, s * (d.wid / 2 - (d.box ? 0.5 : 0.3)), d.lightY[1], zR + 0.03), 0.02));
  }
  if (!d.box && !d.panel) tail.push(box(d.wid * 0.3, 0.022, 0.03, 0, d.lightY[1], zR + 0.015));
  return (CARGEO[type] = { paint: merge(paint), dark: merge(dark), glass: merge(glass), head: merge(head), tail: merge(tail), d });
}

export const CAR_KINDS = Object.keys(CAR_TYPES);

export function makeCar(type, colorIdx, night, wet = false) {
  const G = carGeo(type), S = shared(), d = G.d;
  if (!CARPAINT.length) for (const c of CAR_COLORS) CARPAINT.push(paintMat(c, 0.6));
  const root = new THREE.Group();
  const mesh = (g, m, shadow) => { const x = new THREE.Mesh(g, m); x.castShadow = shadow; root.add(x); return x; };
  mesh(G.paint, CARPAINT[d.box ? 0 : colorIdx % CARPAINT.length], true); mesh(G.dark, S.carDark, true); mesh(G.glass, S.carGlass, false);
  mesh(G.head, S.head, false); mesh(G.tail, S.carTail, false);
  { const wx = d.wid / 2 - 0.12, quads = [[0, 0, d.wid * 0.78, d.L * 1.3], [0, 0, d.wid * 0.46, d.L * 0.97]];
    for (const z of d.wheels) for (const sg of [1, -1]) quads.push([sg * wx, z, 0.26, d.wheelR + 0.2]);
    const blob = new THREE.Mesh(contactGeo('car' + type, quads), S.blob); blob.position.y = 0.03; blob.renderOrder = 1; root.add(blob); }
  if (night) { const beam = new THREE.Mesh(beamGeo('car', wet, d.L, d.lightY[0], d.wid * 0.3), S.beam); beam.renderOrder = 2; root.add(beam); }
  const casters = []; root.traverse((x) => { if (x.isMesh && x.castShadow) casters.push(x); });
  return { root, halfL: d.L, halfW: d.W, type, casters, shadowOn: true };
}
