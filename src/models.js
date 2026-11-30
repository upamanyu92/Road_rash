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
function loft(sections, seg = 18) {
  const pos = [], idx = [], col = [];
  sections.forEach((s, r) => {
    for (let i = 0; i < seg; i++) {
      const th = i / seg * Math.PI * 2, cx = Math.cos(th), sy = Math.sin(th);
      const dep = sy >= 0 ? s.back : s.front;
      const p = s.c.clone().addScaledVector(s.x, cx * s.a).addScaledVector(s.d, sy * dep);
      pos.push(p.x, p.y, p.z); col.push(s.col, s.col, s.col);
    }
  });
  for (let r = 0; r < sections.length - 1; r++) for (let i = 0; i < seg; i++) {
    const a = r * seg + i, b = r * seg + (i + 1) % seg, c = a + seg, d = b + seg;
    idx.push(a, b, c, b, d, c);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('ringCol', new THREE.Float32BufferAttribute(col, 3));
  g.setIndex(idx); g.computeVertexNormals();
  return g;
}
// like fin(), but keeps the per-ring colours a loft carries
function finLoft(g) {
  const n = g.toNonIndexed(), c = n.attributes.ringCol;
  n.deleteAttribute('ringCol'); n.setAttribute('color', c);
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
    jacket.push(C(ball(sh, 0.088, 1, 0.96, 1), YOKE), C(ball(sh.clone().add(V(sg * 0.026, 0.03, 0)), 0.078, 1, 0.6, 1.05), 0.1));
    jacket.push(tube(sh, el, [0.08, 0.079, 0.07, 0.064, 0.06]), ball(el, 0.061));
    jacket.push(C(ball(el.clone().addScaledVector(out, 0.03).add(V(0, -0.012, -0.012)), 0.046, 0.6, 1, 1.05), PAD));
    jacket.push(tube(el, ha.clone().addScaledVector(fore, -0.03), [0.059, 0.062, 0.054, 0.046, 0.041]));
    // gauntlet, fist and thumb
    dark.push(C(tube(ha.clone().addScaledVector(fore, -0.085), ha.clone().addScaledVector(fore, -0.02), [0.046, 0.049, 0.05], 10), BLK));
    dark.push(C(ball(ha, 0.05, 0.92, 0.82, 1.12), 0.03), C(ball(ha.clone().addScaledVector(fore, 0.03).add(V(0, -0.012, 0)), 0.042, 1.02, 0.7, 0.9), 0.05));
    dark.push(C(ball(ha.clone().add(V(-sg * 0.04, 0.004, 0.012)), 0.021, 1, 0.9, 1.5), 0.03), C(box(0.07, 0.014, 0.03, ha.x, ha.y + 0.037, ha.z + 0.012), 0.16));
    // thigh, knee, shin
    dark.push(C(ball(hp, 0.112, 1, 0.95, 1), PANT), C(tube(hp, kn, [0.11, 0.112, 0.102, 0.09, 0.08]), PANT), C(ball(kn, 0.08), PANT));
    dark.push(C(ball(kn.clone().addScaledVector(out, 0.035).add(V(0, 0.01, 0.03)), 0.056, 0.55, 1.1, 1.1), 0.6));
    dark.push(C(tube(kn, an, [0.076, 0.084, 0.078, 0.064, 0.054]), PANT));
    // boot: shaft, shin plate, heel, foot, toe and sole
    const mid = kn.clone().lerp(an, 0.5);
    dark.push(C(tube(mid, an, [0.076, 0.071, 0.064], 10), BOOT), C(ball(mid.clone().lerp(an, 0.4).add(V(0, 0, 0.05)).addScaledVector(shinD, 0), 0.04, 0.9, 1.9, 0.5), 0.3));
    dark.push(C(ball(an, 0.062), BOOT), C(ball(an.clone().addScaledVector(footD, -0.03).add(V(0, -0.04, 0)), 0.05, 0.95, 0.8, 1.1), BOOT));
    dark.push(C(tube(an.clone().add(V(0, -0.025, 0)), to, [0.056, 0.056, 0.05, 0.04], 10), BOOT), C(ball(to, 0.045, 1.05, 0.8, 1.2), BOOT));
    { const down = V(0, 0, 0).crossVectors(out, footD).multiplyScalar(sg).normalize();       // sole follows the foot
      const a = an.clone().addScaledVector(down, 0.078).addScaledVector(footD, -0.065), b = to.clone().addScaledVector(down, 0.042).addScaledVector(footD, 0.05);
      dark.push(C(span(new THREE.BoxGeometry(0.088, 1, 0.022), a, b), 0.008)); }
  }
  const tg = finLoft(torso), rest = merge(jacket);
  return { jacket: mergeGeometries([tg, rest]), dark: merge(dark), skin: merge(skin) };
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
  const liner = new THREE.SphereGeometry(0.133, 16, 10); sc(liner);
  // face: head, brow, nose and cheeks in skin tone; eyes are dark vertex colours
  const face = merge([
    C(ball(V(0, -0.005, 0.012), 0.112, 0.92, 1.08, 1.06), 1), C(ball(V(0, 0.0, 0.128), 0.017, 0.8, 1.5, 1.0), 0.94),
    C(ball(V(0, 0.046, 0.108), 0.06, 1.3, 0.3, 0.5), 0.9), C(ball(V(0.04, -0.012, 0.1), 0.03, 1, 0.8, 0.6), 0.97), C(ball(V(-0.04, -0.012, 0.1), 0.03, 1, 0.8, 0.6), 0.97),
    C(ball(V(0.037, 0.022, 0.1185), 0.0135, 1.5, 0.75, 0.5), 1.25, 1.25, 1.22), C(ball(V(-0.037, 0.022, 0.1185), 0.0135, 1.5, 0.75, 0.5), 1.25, 1.25, 1.22),
    C(ball(V(0.037, 0.022, 0.1238), 0.0072, 1, 1, 0.5), 0.02, 0.015, 0.012), C(ball(V(-0.037, 0.022, 0.1238), 0.0072, 1, 1, 0.5), 0.02, 0.015, 0.012),
    C(box(0.036, 0.006, 0.01, 0.038, 0.04, 0.113, 0, 0, -0.12), 0.12, 0.08, 0.06), C(box(0.036, 0.006, 0.01, -0.038, 0.04, 0.113, 0, 0, 0.12), 0.12, 0.08, 0.06),
  ]);

  // weapons: origin at the grip, business end along +Y
  const W = {};
  { const pts = [[0.0, -0.065], [0.024, -0.06], [0.026, -0.045], [0.015, -0.03], [0.0145, 0.2], [0.019, 0.36], [0.032, 0.56], [0.034, 0.74], [0.03, 0.79], [0.0, 0.805]].map((p) => new THREE.Vector2(p[0], p[1]));
    const g = fin(C(new THREE.LatheGeometry(pts, 12), 0.78, 0.6, 0.38)), p = g.attributes.position, c = g.attributes.color;
    for (let i = 0; i < p.count; i++) if (p.getY(i) < 0.2) c.setXYZ(i, 0.06, 0.06, 0.07);       // grip tape
    W.bat = g; }
  { const parts = [];
    for (let k = 0; k < 12; k++) { const l = new THREE.TorusGeometry(0.03, 0.0095, 5, 8); l.scale(1, 1.35, 1); l.rotateY(k % 2 ? Math.PI / 2 : 0); l.translate(0, 0.02 + k * 0.086, 0); parts.push(C(l, 0.62, 0.64, 0.68)); }
    W.chain = merge(parts); }
  { const blade = profile([[-0.012, 0.11], [0.02, 0.11], [0.03, 0.3], [0.05, 0.5], [0.046, 0.58], [0.0, 0.64], [-0.02, 0.6], [-0.014, 0.3]], 0.006, 0.0025, { crease: 0.4 });
    W.machete = merge([C(blade, 0.82, 0.84, 0.88), C(box(0.026, 0.14, 0.034, 0, 0.035, 0.002), 0.05, 0.035, 0.025), C(box(0.03, 0.014, 0.05, 0, 0.108, 0.004), 0.3, 0.26, 0.16)]); }
  { const pts = []; const N = 14;
    for (let i = 0; i <= N; i++) { const f = i / N, y = 0.15 + f * 0.74; pts.push([0.016 - 0.05 * f * f - (i === N ? 0.012 : 0), y]); }
    for (let i = N; i >= 0; i--) { const f = i / N, y = 0.15 + f * 0.74 - (i === N ? 0.03 : 0); pts.push([-0.014 - 0.05 * f * f, y]); }
    const blade = profile(pts, 0.007, 0.003, { crease: 0.4 });
    const grip = new THREE.CylinderGeometry(0.0155, 0.017, 0.27, 8); grip.scale(1, 1, 1.3); grip.translate(0, 0.0, 0);
    const guard = new THREE.CylinderGeometry(0.04, 0.04, 0.008, 14); guard.translate(0, 0.142, 0);
    const pommel = new THREE.CylinderGeometry(0.018, 0.016, 0.02, 8); pommel.translate(0, -0.143, 0);
    W.katana = merge([C(blade, 0.9, 0.92, 0.96), C(grip, 0.03, 0.03, 0.035), C(guard, 0.35, 0.3, 0.16), C(pommel, 0.35, 0.3, 0.16)]); }
  { const g = new THREE.CylinderGeometry(0.019, 0.019, 0.62, 10); g.translate(0, 0.25, 0);
    const h = new THREE.CylinderGeometry(0.014, 0.014, 0.11, 8); h.rotateZ(Math.PI / 2); h.translate(0.05, 0.08, 0);
    W.baton = merge([C(g, 0.03), C(h, 0.03)]); }
  RIDER = { jacket: base.jacket, dark: base.dark, skin: base.skin, helmet, visor, liner, face, weapons: W };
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
  SH.steel = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.26, metalness: 0.95 });
  SH.wood = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.6, metalness: 0 });
  SH.baton = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.5, metalness: 0.2 });
  SH.visor = new THREE.MeshPhysicalMaterial({ color: 0x0c1016, roughness: 0.05, metalness: 0.4, transparent: true, opacity: 0.5, clearcoat: 1, depthWrite: false });
  SH.liner = new THREE.MeshBasicMaterial({ color: 0x050506, side: THREE.BackSide });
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
    SH.patchPos = J.hip.clone().lerp(J.chest, 0.5).addScaledVector(back, 0.156);
    SH.patchQuat = new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(V(-1, 0, 0), spine, back));
    // the same patch when the rider is tucked in behind the screen
    const K = riderJoints('tuck'), sp2 = K.chest.clone().sub(K.hip).normalize(), bk2 = V(0, sp2.z, -sp2.y);
    SH.patchPosT = K.hip.clone().lerp(K.chest, 0.5).addScaledVector(bk2, 0.156);
    SH.patchQuatT = new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(V(-1, 0, 0), sp2, bk2));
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

  // rider -> body (animated offsets) -> fig (this rider's build) -> meshes
  const rider = new THREE.Group(), body = new THREE.Group(), fig = new THREE.Group(); rider.add(body); body.add(fig); tilt.add(rider);
  const bw = o.build ? o.build[0] : 1, bh = o.build ? o.build[1] : 1;
  fig.scale.set(bw, bh, lerp(1, bw, 0.6)); fig.position.set(0, -0.9 * (bh - 1), 0.34 * (lerp(1, bw, 0.6) - 1));
  const jacketMat = new THREE.MeshStandardMaterial({ color: o.jacket || o.color, vertexColors: true, roughness: 0.52, metalness: 0.08 });
  const helmetMat = new THREE.MeshPhysicalMaterial({ color: o.helmet, vertexColors: true, roughness: 0.22, metalness: 0.15, clearcoat: 1, clearcoatRoughness: 0.04 });
  const skinMat = new THREE.MeshStandardMaterial({ color: o.skin || '#c99672', vertexColors: true, roughness: 0.62, metalness: 0 });
  mats.push(jacketMat, helmetMat, skinMat);
  const jacket = new THREE.Mesh(R.jacket, jacketMat), dark = new THREE.Mesh(R.dark, S.leather), skin = new THREE.Mesh(R.skin, skinMat);
  const helmet = new THREE.Group(), shell = new THREE.Mesh(R.helmet, helmetMat);
  const visor = new THREE.Mesh(R.visor, S.visor); visor.renderOrder = 3;
  helmet.add(shell, new THREE.Mesh(R.liner, S.liner), new THREE.Mesh(R.face, skinMat), visor);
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
