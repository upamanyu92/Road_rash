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

// Every part ends up as non-indexed position + normal + colour.
function fin(g) {
  const col = g.userData.col || [1, 1, 1];
  if (g.index) g = g.toNonIndexed();
  for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'normal') g.deleteAttribute(k);
  if (!g.attributes.normal) g.computeVertexNormals();
  const n = g.attributes.position.count, c = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) { c[i * 3] = col[0]; c[i * 3 + 1] = col[1]; c[i * 3 + 2] = col[2]; }
  g.setAttribute('color', new THREE.BufferAttribute(c, 3));
  return g;
}
const merge = (list) => mergeGeometries(list.map(fin));
const C = (g, r, gg = r, b = r) => { g.userData.col = [r, gg, b]; return g; };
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
    0.37, 0.06, { spline: true, taper: (z) => lerp(0.68, 1, smoothstep(-0.19, 0.12, z)) }));
  paint.push(profile([[-0.15, 0.8], [-0.52, 0.795], [-0.6, 0.86], [-0.84, 0.955], [-1.13, 1.035], [-1.07, 0.93], [-0.8, 0.8], [-0.5, 0.7], [-0.17, 0.66]],
    0.25, 0.03, { taper: (z) => lerp(1, 0.42, smoothstep(-0.7, -1.13, z)) }));
  { const f = new THREE.TorusGeometry(0.345, 0.026, 6, 16, 1.9); f.rotateZ(0.45); f.rotateY(-Math.PI / 2); f.scale(3.2, 1, 1); f.translate(0, 0.31, 0.74); paint.push(f); }
  for (const s of [1, -1]) paint.push(ball(V(s * 0.315, 1.085, 0.69), 0.045, 0.9, 0.62, 0.35));

  // tyres, seat, engine, plastics
  const TYRE = 0.016, PL = 0.028;
  { const t = new THREE.TorusGeometry(0.243, 0.068, 12, 30); t.rotateY(Math.PI / 2); t.scale(1.15, 1, 1); t.translate(0, 0.311, 0.74); dark.push(C(t, TYRE)); }
  { const t = new THREE.TorusGeometry(0.232, 0.088, 12, 30); t.rotateY(Math.PI / 2); t.scale(1.2, 1, 1); t.translate(0, 0.32, -0.68); dark.push(C(t, TYRE)); }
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
    chrome.push(C(limb(V(s * 0.1, 0.63, 0.627), V(s * 0.1, 0.99, 0.5), 0.03, 0.03, 10), ...GOLD));
    chrome.push(C(limb(V(s * 0.1, 0.311, 0.74), V(s * 0.1, 0.63, 0.627), 0.021, 0.021, 10), 0.9));
    chrome.push(C(limb(V(s * 0.16, 0.9, 0.4), V(s * 0.15, 0.46, -0.2), 0.042, 0.046, 6), ...ALU));
    chrome.push(C(limb(V(s * 0.11, 0.45, -0.2), V(s * 0.11, 0.32, -0.68), 0.036, 0.03, 6), ...ALU));
    chrome.push(C(disc(0.128, 0.008, s * 0.085, 0.311, 0.74), 0.16));
    chrome.push(C(box(0.03, 0.075, 0.045, s * 0.1, 0.255, 0.652, 0.35, 0, 0), ...GOLD));
    dark.push(C(limb(V(s * 0.1, 0.975, 0.5), V(s * 0.33, 0.955, 0.415), 0.014, 0.014, 6), PL));
    dark.push(C(limb(V(s * 0.24, 0.962, 0.447), V(s * 0.34, 0.954, 0.411), 0.021, 0.021, 8), 0.015));
    dark.push(C(limb(V(s * 0.17, 0.42, -0.3), V(s * 0.27, 0.42, -0.3), 0.014, 0.014, 6), 0.2));
    dark.push(C(limb(V(s * 0.15, 1.0, 0.72), V(s * 0.3, 1.08, 0.7), 0.01, 0.01, 5), PL));
  }
  chrome.push(C(disc(0.105, 0.008, -0.1, 0.32, -0.68), 0.16));
  chrome.push(C(limb(V(-0.13, 0.27, 0.1), V(-0.17, 0.33, -0.34), 0.03, 0.032, 10), ...TI));
  chrome.push(C(limb(V(-0.185, 0.36, -0.36), V(-0.2, 0.585, -0.84), 0.058, 0.064, 14), ...TI));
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
export const HEAD_RIDE = V(0, 1.385, 0.3), HEAD_RUN = V(0, 1.7, 0.08);
export const HAND_REST = { 1: V(0.3, 0.985, 0.43), [-1]: V(-0.3, 0.985, 0.43) };
export const HAND_PUNCH = { 1: V(0.93, 1.22, 0.18), [-1]: V(-0.93, 1.22, 0.18) };

function riderJoints(pose) {
  const J = {};
  if (pose === 'runA' || pose === 'runB') {
    const a = pose === 'runA' ? 1 : -1;
    J.hip = V(0, 0.95, 0); J.chest = V(0, 1.42, 0.06); J.neck = V(0, 1.6, 0.08);
    for (const sg of [1, -1]) {
      const k = sg * a, fwd = k > 0;
      J['sh' + sg] = V(sg * 0.215, 1.44, 0.05);
      J['el' + sg] = V(sg * 0.26, 1.18, -k * 0.15); J['ha' + sg] = V(sg * 0.25, 1.04, -k * 0.3 + 0.13);
      J['hp' + sg] = V(sg * 0.12, 0.93, 0);
      J['kn' + sg] = V(sg * 0.12, 0.53, fwd ? 0.27 : -0.05);
      J['an' + sg] = V(sg * 0.12, fwd ? 0.11 : 0.25, fwd ? 0.15 : -0.45);
      J['to' + sg] = V(sg * 0.12, fwd ? 0.06 : 0.13, fwd ? 0.34 : -0.36);
    }
    return J;
  }
  J.hip = V(0, 0.9, -0.34); J.chest = V(0, 1.19, 0.1); J.neck = V(0, 1.3, 0.24);
  for (const sg of [1, -1]) {
    J['sh' + sg] = V(sg * 0.215, 1.2, 0.13); J['el' + sg] = V(sg * 0.325, 1.04, 0.29); J['ha' + sg] = HAND_REST[sg].clone();
    J['hp' + sg] = V(sg * 0.13, 0.88, -0.34); J['kn' + sg] = V(sg * 0.225, 0.75, 0.08);
    J['an' + sg] = V(sg * 0.21, 0.44, -0.3); J['to' + sg] = V(sg * 0.22, 0.39, -0.12);
  }
  const sg = pose.endsWith('L') ? 1 : -1;
  if (pose.startsWith('punch')) { J['el' + sg] = V(sg * 0.57, 1.24, 0.14); J['ha' + sg] = HAND_PUNCH[sg].clone(); }
  if (pose.startsWith('kick')) { J['kn' + sg] = V(sg * 0.45, 0.76, 0.0); J['an' + sg] = V(sg * 0.89, 0.66, 0.04); J['to' + sg] = V(sg * 1.05, 0.72, 0.07); }
  return J;
}

function riderParts(pose) {
  const J = riderJoints(pose), jacket = [], dark = [], BLK = 0.045, LEG = 0.035;
  const spine = J.chest.clone().sub(J.hip).normalize(), back = V(0, spine.z, -spine.y);
  const torso = new THREE.CylinderGeometry(0.218, 0.172, 1, 14, 1); torso.scale(1, 1, 0.76);
  jacket.push(span(torso, J.hip, J.chest));
  jacket.push(ball(J.chest, 0.228, 1, 0.66, 0.8));
  { const a = J.hip.clone().lerp(J.chest, 0.74).addScaledVector(back, 0.11), b = J.chest.clone().addScaledVector(back, 0.135);
    jacket.push(C(limb(a, b, 0.055, 0.09, 10), BLK), C(ball(b, 0.09, 1, 1, 1.1), BLK)); }
  dark.push(C(limb(J.chest.clone().lerp(J.neck, 0.2), J.neck, 0.07, 0.062, 8), 0.03));
  dark.push(C(ball(J.hip, 0.185, 1, 0.82, 0.88), LEG));
  for (const sg of [1, -1]) {
    const sh = J['sh' + sg], el = J['el' + sg], ha = J['ha' + sg], hp = J['hp' + sg], kn = J['kn' + sg], an = J['an' + sg], to = J['to' + sg];
    jacket.push(C(ball(sh, 0.09), BLK), limb(sh, el, 0.076, 0.066), C(ball(el, 0.068), BLK), limb(el, ha, 0.064, 0.052));
    jacket.push(C(ball(el.clone().add(V(sg * 0.045, -0.02, 0)), 0.04, 0.6, 1, 1), 0.5));
    dark.push(C(ball(kn.clone().add(V(sg * 0.06, 0, 0.02)), 0.055, 0.5, 1.1, 1.1), 0.6), C(box(0.07, 0.03, 0.2, an.x, an.y - 0.055, (an.z + to.z) / 2 + 0.01), 0.015));
    dark.push(C(ball(ha, 0.064, 1, 0.9, 1.15), 0.03), C(limb(hp, kn, 0.1, 0.084), LEG), C(ball(kn, 0.086), 0.22), C(limb(kn, an, 0.078, 0.062), LEG),
      C(ball(an, 0.066), 0.02), C(limb(an, to, 0.066, 0.058), 0.02), C(ball(to, 0.06, 1, 0.85, 1.1), 0.02));
  }
  return { jacket: merge(jacket), dark: merge(dark) };
}

let RIDER = null;
export const MORPH = { punchL: 0, punchR: 1, kickL: 2, kickR: 3, runA: 4, runB: 5 };
function riderGeo() {
  if (RIDER) return RIDER;
  const base = riderParts('ride');
  const poses = ['punchL', 'punchR', 'kickL', 'kickR', 'runA', 'runB'].map(riderParts);
  base.jacket.morphAttributes.position = poses.map((p) => p.jacket.attributes.position);
  base.dark.morphAttributes.position = poses.map((p) => p.dark.attributes.position);
  // full-face helmet: shell takes the material colour, visor and trim are dark vertex colours
  const shell = new THREE.SphereGeometry(0.142, 48, 20); shell.scale(1, 1.03, 1.2);
  const visor = new THREE.SphereGeometry(0.1445, 18, 6, Math.PI / 2 - 1.12, 2.24, 1.12, 0.62); visor.scale(1, 1.03, 1.2);
  const chin = new THREE.SphereGeometry(0.1, 12, 8); chin.scale(1.08, 0.5, 0.8); chin.translate(0, -0.078, 0.07);
  const vent = box(0.05, 0.012, 0.09, 0, 0.142, 0.03);
  const fin2 = profile([[-0.05, 0.1], [-0.19, 0.035], [-0.185, 0.0], [-0.04, 0.06]], 0.1, 0.008);
  const helmet = merge([shell, C(visor, 0.012, 0.014, 0.02), chin, C(vent, 0.03), fin2]);
  { // contrast stripe over the crown
    const hp = helmet.attributes.position, hc = helmet.attributes.color;
    for (let i = 0; i < hp.count; i += 3) {
      const cx = (hp.getX(i) + hp.getX(i + 1) + hp.getX(i + 2)) / 3, cy = (hp.getY(i) + hp.getY(i + 1) + hp.getY(i + 2)) / 3;
      if (hc.getX(i) > 0.9 && Math.abs(cx) < 0.034 && cy > -0.03) for (let k = 0; k < 3; k++) hc.setXYZ(i + k, 0.07, 0.07, 0.08);
    }
  }
  const club = new THREE.CylinderGeometry(0.038, 0.022, 0.8, 10); club.translate(0, 0.37, 0);
  const chainParts = [];
  for (let k = 0; k < 9; k++) { const l = new THREE.TorusGeometry(0.03, 0.009, 5, 8); l.rotateY(k % 2 ? Math.PI / 2 : 0); l.rotateX(Math.PI / 2); l.translate(0, 0.06 + k * 0.1, 0); chainParts.push(l); }
  RIDER = { jacket: base.jacket, dark: base.dark, helmet, club: fin(club), chain: merge(chainParts) };
  return RIDER;
}

// ------------------------------------------------------------- materials
const SH = {};
function shared() {
  if (SH.dark) return SH;
  SH.dark = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.6, metalness: 0.15 });
  SH.chrome = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.2, metalness: 1 });
  SH.rim = new THREE.MeshStandardMaterial({ color: 0x1a1b1e, roughness: 0.32, metalness: 0.9 });
  SH.glass = new THREE.MeshPhysicalMaterial({ color: 0x0a0d12, roughness: 0.04, metalness: 0.3, transparent: true, opacity: 0.6, clearcoat: 1 });
  SH.leather = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.5, metalness: 0.1 });
  SH.weapon = new THREE.MeshStandardMaterial({ color: 0x8a8e94, roughness: 0.32, metalness: 0.95 });
  SH.wood = new THREE.MeshStandardMaterial({ color: 0x6b4526, roughness: 0.65, metalness: 0 });
  SH.baton = new THREE.MeshStandardMaterial({ color: 0x0c0c0e, roughness: 0.5, metalness: 0.2 });
  SH.head = new THREE.MeshBasicMaterial({ color: 0xffffff });
  SH.carTail = new THREE.MeshBasicMaterial({ color: 0xffffff });
  SH.carDark = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.6, metalness: 0.25 });
  SH.carGlass = new THREE.MeshPhysicalMaterial({ color: 0x080b10, roughness: 0.03, metalness: 0.55, clearcoat: 1 });
  SH.blobTex = TX.blobShadow(); SH.glowTex = TX.glowTexture();
  SH.blob = new THREE.MeshBasicMaterial({ map: SH.blobTex, transparent: true, depthWrite: false, opacity: 0.75, color: 0x000000, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3 });
  SH.beam = new THREE.MeshBasicMaterial({ map: SH.glowTex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false, color: new THREE.Color(0.3, 0.27, 0.2), polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 });
  SH.plane = new THREE.PlaneGeometry(1, 1); SH.plane.rotateX(-Math.PI / 2);
  { // placement of the back patch: lying on the rider's back, reading left-to-right from behind
    const J = riderJoints('ride'), spine = J.chest.clone().sub(J.hip).normalize(), back = V(0, spine.z, -spine.y);
    SH.patchGeo = new THREE.PlaneGeometry(0.3, 0.3);
    SH.patchPos = J.hip.clone().lerp(J.chest, 0.47).addScaledVector(back, 0.172);
    SH.patchQuat = new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(V(-1, 0, 0), spine, back));
  }
  return SH;
}
export function setNight(night) {
  const S = shared();
  if (night) { S.head.color.setRGB(5, 4.6, 3.6); S.carTail.color.setRGB(3.2, 0.14, 0.06); }
  else { S.head.color.setRGB(2.2, 2.1, 1.85); S.carTail.color.setRGB(1.1, 0.06, 0.03); }
  S.blob.opacity = night ? 0.5 : 0.7;
}

function paintMat(color, metal = 0.5) {
  return new THREE.MeshPhysicalMaterial({ color, vertexColors: true, metalness: metal, roughness: 0.42, clearcoat: 1, clearcoatRoughness: 0.06 });
}

export function makeBiker(o, night) {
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

  const rider = new THREE.Group(), body = new THREE.Group(); rider.add(body); tilt.add(rider);
  const jacketMat = new THREE.MeshStandardMaterial({ color: o.jacket || o.color, vertexColors: true, roughness: 0.55, metalness: 0.08 });
  const helmetMat = new THREE.MeshPhysicalMaterial({ color: o.helmet, vertexColors: true, roughness: 0.22, metalness: 0.15, clearcoat: 1, clearcoatRoughness: 0.04 });
  mats.push(jacketMat, helmetMat);
  const jacket = new THREE.Mesh(R.jacket, jacketMat), dark = new THREE.Mesh(R.dark, S.leather), helmet = new THREE.Mesh(R.helmet, helmetMat);
  jacket.castShadow = dark.castShadow = helmet.castShadow = true;
  jacket.frustumCulled = dark.frustumCulled = false;
  helmet.position.copy(HEAD_RIDE); helmet.rotation.x = 0.22;
  body.add(jacket, dark, helmet);
  const weapon = new THREE.Mesh(R.club, S.wood); weapon.visible = false; weapon.castShadow = true; body.add(weapon);
  // name and race number across the back of the leathers
  const jc = new THREE.Color(o.jacket || o.color), lum = jc.r * 0.3 + jc.g * 0.6 + jc.b * 0.1;
  const patchTex = TX.backPatch(o.isCop ? 'POLICE' : (o.name || ''), o.isCop ? '' : (o.number || ''), lum > 0.25 ? '#101114' : '#f4f4f4');
  const patchMat = new THREE.MeshStandardMaterial({ map: patchTex, alphaTest: 0.4, roughness: 0.6, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
  mats.push(patchMat, patchTex);
  const patch = new THREE.Mesh(S.patchGeo, patchMat); patch.position.copy(S.patchPos); patch.quaternion.copy(S.patchQuat); body.add(patch);

  const blob = new THREE.Mesh(S.plane, S.blob); blob.scale.set(1.15, 1, 2.9); blob.position.y = 0.03; blob.renderOrder = 1; root.add(blob);
  let beam = null;
  if (night) { beam = new THREE.Mesh(S.plane, S.beam); beam.scale.set(7, 1, 22); beam.position.set(0, 0.05, 11); beam.renderOrder = 2; root.add(beam); }

  let cop = null;
  if (o.isCop) {
    const mk = (hex, x) => { const m = new THREE.MeshBasicMaterial({ color: hex }); mats.push(m); const b = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.07, 0.12), m); b.position.set(x, 1.09, -1.0); tilt.add(b); return m; };
    const g = new THREE.MeshBasicMaterial({ map: S.glowTex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false }); mats.push(g);
    const pool = new THREE.Mesh(S.plane, g); pool.scale.set(9, 1, 9); pool.position.set(0, 0.06, -0.5); pool.renderOrder = 2; root.add(pool);
    cop = { red: mk(0xff0000, 0.09), blue: mk(0x0030ff, -0.09), pool: g };
  }
  const casters = []; root.traverse((x) => { if (x.isMesh && x.castShadow) casters.push(x); });
  return { root, tilt, rider, body, jacket, dark, helmet, weapon, patch, rimF, rimR, tailMat, blob, beam, cop, mats, night, casters, shadowOn: true };
}

export function setWeaponMesh(model, kind) {
  const R = riderGeo(), S = shared();
  model.weapon.visible = !!kind;
  if (kind === 'chain') { model.weapon.geometry = R.chain; model.weapon.material = S.weapon; }
  else if (kind === 'club') { model.weapon.geometry = R.club; model.weapon.material = S.wood; }
  else if (kind === 'baton') { model.weapon.geometry = R.club; model.weapon.material = S.baton; }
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
  }
  if (d.panel) paint.push(box(hwB * 2 + 0.03, yt - yb - 0.1, 2.3, 0, (yb + yt) / 2 - 0.02, -1.1));
  if (!d.box) for (const s of [1, -1]) {
    const y0s = d.low[0][1] + 0.16, zs = [z0b - 0.12, (z0t + z1t) / 2 + 0.1, Math.max(z1b + 0.1, z1t - 0.1)];
    for (const z of zs) dark.push(C(box(0.012, yb - y0s - 0.06, 0.02, s * (d.wid / 2 + 0.001), (yb + y0s) / 2, z), 0.02));
    for (const z of [zs[0] - 0.75, zs[1] - 0.8]) dark.push(C(box(0.014, 0.025, 0.13, s * (d.wid / 2 + 0.004), yb - 0.13, z), 0.6));
    dark.push(C(box(0.012, 0.012, zs[0] - zs[2], s * (d.wid / 2 + 0.001), y0s + 0.05, (zs[0] + zs[2]) / 2), 0.02));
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
  dark.push(C(box(0.46, 0.12, 0.02, 0, y0 + 0.13, zF + 0.05), 0.85), C(box(0.46, 0.12, 0.02, 0, d.box ? 0.9 : y0 + 0.3, zR - 0.05), 0.85));
  for (const z of d.wheels) for (const s of [1, -1]) {
    const x = s * (d.wid / 2 - 0.12);
    dark.push(C(disc(d.wheelR, 0.25, x, d.wheelR, z, 20), 0.016));
    dark.push(C(disc(d.wheelR * 0.62, 0.02, x + s * 0.125, d.wheelR, z, 14), 0.5, 0.52, 0.55));
    dark.push(C(disc(d.wheelR + 0.07, 0.03, s * (d.wid / 2 - 0.005), d.wheelR + 0.02, z, 20), 0.012));
  }
  for (const s of [1, -1]) {
    head.push(box(0.4, 0.13, 0.06, s * (d.wid / 2 - 0.33), d.lightY[0], zF - 0.025));
    tail.push(box(0.36, 0.12, 0.06, s * (d.wid / 2 - (d.box ? 0.5 : 0.3)), d.lightY[1], zR + 0.02));
  }
  return (CARGEO[type] = { paint: merge(paint), dark: merge(dark), glass: merge(glass), head: merge(head), tail: merge(tail), d });
}

export const CAR_KINDS = Object.keys(CAR_TYPES);

export function makeCar(type, colorIdx, night) {
  const G = carGeo(type), S = shared(), d = G.d;
  if (!CARPAINT.length) for (const c of CAR_COLORS) CARPAINT.push(paintMat(c, 0.6));
  const root = new THREE.Group();
  const mesh = (g, m, shadow) => { const x = new THREE.Mesh(g, m); x.castShadow = shadow; root.add(x); return x; };
  mesh(G.paint, CARPAINT[d.box ? 0 : colorIdx % CARPAINT.length], true); mesh(G.dark, S.carDark, true); mesh(G.glass, S.carGlass, false);
  mesh(G.head, S.head, false); mesh(G.tail, S.carTail, false);
  const blob = new THREE.Mesh(S.plane, S.blob); blob.scale.set(d.wid * 1.5, 1, d.L * 2.5); blob.position.y = 0.03; blob.renderOrder = 1; root.add(blob);
  if (night) { const beam = new THREE.Mesh(S.plane, S.beam); beam.scale.set(9, 1, 26); beam.position.set(0, 0.05, d.L + 11); beam.renderOrder = 2; root.add(beam); }
  const casters = []; root.traverse((x) => { if (x.isMesh && x.castShadow) casters.push(x); });
  return { root, halfL: d.L, halfW: d.W, type, casters, shadowOn: true };
}
