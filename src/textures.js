// Every texture in the game is painted here at load time on 2D canvases —
// there are no image files to download.
import * as THREE from 'three';
import { mulberry32, clamp, lerp } from './util.js';

export function mk(w, h) {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  return c;
}

export function tex(c, o = {}) {
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = o.linear ? THREE.NoColorSpace : THREE.SRGBColorSpace;
  if (!o.clamp) t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.anisotropy = o.aniso || 4;
  return t;
}

function wrapDraw(W, H, x, y, r, fn) {
  for (let ox = -1; ox <= 1; ox++) for (let oy = -1; oy <= 1; oy++) {
    const X = x + ox * W, Y = y + oy * H;
    if (X + r < 0 || X - r > W || Y + r < 0 || Y - r > H) continue;
    fn(X, Y);
  }
}

export function normalFromHeight(h, W, H, strength) {
  const c = mk(W, H), g = c.getContext('2d'), img = g.createImageData(W, H), d = img.data;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const l = h[y * W + ((x - 1 + W) % W)], r = h[y * W + ((x + 1) % W)];
    const u = h[((y - 1 + H) % H) * W + x], dn = h[((y + 1) % H) * W + x];
    let nx = (l - r) * strength, ny = (dn - u) * strength, nz = 1;
    const il = 1 / Math.hypot(nx, ny, nz);
    const i = (y * W + x) * 4;
    d[i] = (nx * il * 0.5 + 0.5) * 255; d[i + 1] = (ny * il * 0.5 + 0.5) * 255; d[i + 2] = (nz * il * 0.5 + 0.5) * 255; d[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  return c;
}

function boxBlurWrap(h, W, H) {
  const o = new Float32Array(h.length);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    let s = 0;
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) s += h[((y + dy + H) % H) * W + ((x + dx + W) % W)];
    o[y * W + x] = s / 9;
  }
  return o;
}

// Fine random grain — used as the micro-surface of asphalt and soil.
export function grainNormal(size, seed, strength, blur = 1) {
  const r = mulberry32(seed);
  let h = new Float32Array(size * size);
  for (let i = 0; i < h.length; i++) h[i] = r();
  for (let b = 0; b < blur; b++) h = boxBlurWrap(h, size, size);
  return tex(normalFromHeight(h, size, size, strength), { linear: true, aniso: 8 });
}

// Tileable sum-of-sines height field (integer wave numbers wrap seamlessly).
function waveField(size, seed, waves, maxK, falloff) {
  const r = mulberry32(seed), h = new Float32Array(size * size);
  const W = [];
  for (let i = 0; i < waves; i++) {
    const kx = Math.round((r() * 2 - 1) * maxK), ky = Math.round((r() * 2 - 1) * maxK);
    const k = Math.hypot(kx, ky) || 1;
    W.push([kx, ky, Math.pow(k, -falloff), r() * 6.283]);
  }
  let mn = 1e9, mx = -1e9;
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    let s = 0;
    for (const w of W) s += w[2] * Math.sin(6.2831853 * (w[0] * x + w[1] * y) / size + w[3]);
    h[y * size + x] = s; if (s < mn) mn = s; if (s > mx) mx = s;
  }
  for (let i = 0; i < h.length; i++) h[i] = (h[i] - mn) / (mx - mn);
  return h;
}

export function waterNormal() {
  const h = waveField(256, 77, 46, 14, 0.9);
  return tex(normalFromHeight(h, 256, 256, 9), { linear: true, aniso: 4 });
}

// Roughness map with puddles for the rain-soaked city road.
export function wetRoughness() {
  const S = 256, h = waveField(S, 913, 30, 6, 1.1), c = mk(S, S), g = c.getContext('2d');
  const img = g.createImageData(S, S), d = img.data, r = mulberry32(5);
  for (let i = 0; i < S * S; i++) {
    const p = clamp((h[i] - 0.42) / 0.16, 0, 1);
    const v = lerp(0.36, 0.05, p * p * (3 - 2 * p)) * 255 + (r() - 0.5) * 14;
    d[i * 4] = d[i * 4 + 1] = d[i * 4 + 2] = v; d[i * 4 + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  return tex(c, { linear: true, aniso: 8 });
}

// Asphalt with wear, cracks, tar patches and painted lane lines.
// One tile spans the full paved width (11 m) by 24 m of road.
export function asphalt(seed, wet, size = 1024) {
  const W = 1024, H = 1024, c = mk(size, size), g = c.getContext('2d'), r = mulberry32(seed);
  g.scale(size / 1024, size / 1024);
  g.fillStyle = wet ? '#232427' : '#4a4a4c';
  g.fillRect(0, 0, W, H);
  for (let i = 0; i < 90; i++) {
    const x = r() * W, y = r() * H, rad = 40 + r() * 170, dark = r() < 0.55;
    wrapDraw(W, H, x, y, rad, (X, Y) => {
      const gr = g.createRadialGradient(X, Y, 0, X, Y, rad);
      gr.addColorStop(0, dark ? 'rgba(0,0,0,0.12)' : 'rgba(255,255,255,0.055)');
      gr.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = gr; g.fillRect(X - rad, Y - rad, rad * 2, rad * 2);
    });
  }
  // darkened wheel paths in each lane
  for (const lc of [0.25, 0.75]) for (const off of [-0.072, 0.072]) {
    const x = (lc + off) * W, gr = g.createLinearGradient(x - 56, 0, x + 56, 0);
    gr.addColorStop(0, 'rgba(0,0,0,0)'); gr.addColorStop(0.5, wet ? 'rgba(0,0,0,0.22)' : 'rgba(0,0,0,0.17)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
    g.fillStyle = gr; g.fillRect(x - 56, 0, 112, H);
  }
  // tar patches
  for (let i = 0; i < 5; i++) {
    const w = 70 + r() * 160, h = 90 + r() * 260, x = 40 + r() * (W - w - 80), y = 20 + r() * (H - h - 40);
    g.fillStyle = 'rgba(18,18,20,0.26)'; g.fillRect(x, y, w, h);
    g.strokeStyle = 'rgba(8,8,9,0.5)'; g.lineWidth = 3; g.strokeRect(x, y, w, h);
  }
  // cracks and tar snakes
  for (let i = 0; i < 18; i++) {
    let x = r() * W, y = 30 + r() * (H - 300), a = Math.PI / 2 + (r() - 0.5) * 1.2;
    g.strokeStyle = i % 3 ? 'rgba(12,12,13,0.7)' : 'rgba(6,6,7,0.85)'; g.lineWidth = i % 3 ? 1 + r() * 1.3 : 3 + r() * 2;
    g.beginPath(); g.moveTo(x, y);
    const n = 14 + (r() * 34 | 0);
    for (let k = 0; k < n; k++) { a += (r() - 0.5) * 0.9; x += Math.cos(a) * 8; y += Math.sin(a) * 8; if (y > H - 12) break; g.lineTo(x, y); }
    g.stroke();
  }
  // rubber laid down by braking tyres, and transverse paving seams
  g.lineCap = 'round';
  for (let i = 0; i < 9; i++) {
    const lane = r() < 0.5 ? 0.25 : 0.75, x = (lane + (r() - 0.5) * 0.2) * W, y0 = r() * H * 0.6, len = 120 + r() * 300, bend = (r() - 0.5) * 50;
    for (const off of [-9, 9]) {
      g.strokeStyle = `rgba(8,8,9,${0.16 + r() * 0.16})`; g.lineWidth = 7 + r() * 4;
      g.beginPath(); g.moveTo(x + off, y0); g.quadraticCurveTo(x + off + bend, y0 + len / 2, x + off + bend * 1.6, y0 + len); g.stroke();
    }
  }
  for (const y of [H * 0.27, H * 0.77]) { g.strokeStyle = 'rgba(10,10,11,0.5)'; g.lineWidth = 2.2; g.beginPath(); g.moveTo(0, y); g.lineTo(W, y + (r() - 0.5) * 6); g.stroke(); }
  // aggregate speckle (per device pixel, so it stays crisp at any size)
  const img = g.getImageData(0, 0, size, size), d = img.data;
  for (let p = 0; p < d.length; p += 4) {
    let n = (r() - 0.5) * 24; const q = r();
    if (q < 0.03) n += 18 + r() * 34; else if (q < 0.06) n -= 20;
    d[p] += n; d[p + 1] += n; d[p + 2] += n * 1.03;
  }
  g.putImageData(img, 0, 0);
  // painted lines
  const mW = W / 11;
  const paint = (u, wm, color, y0, y1) => { g.fillStyle = color; g.fillRect(u * W - wm * mW / 2, y0, wm * mW, y1 - y0); };
  const white = wet ? 'rgba(225,228,232,0.9)' : 'rgba(232,230,220,0.9)';
  paint(0.42 / 11, 0.16, white, 0, H); paint(1 - 0.42 / 11, 0.16, white, 0, H);
  const yel = wet ? 'rgba(235,190,50,0.92)' : 'rgba(238,186,44,0.93)';
  const dash = H * 4 / 24;
  paint(0.5, 0.16, yel, 0, dash); paint(0.5, 0.16, yel, H / 2, H / 2 + dash);
  // wear on the paint
  for (let i = 0; i < 7000; i++) {
    const which = r(), u = which < 0.33 ? 0.42 / 11 : which < 0.66 ? 1 - 0.42 / 11 : 0.5;
    const x = u * W + (r() - 0.5) * 0.2 * mW, y = r() * H;
    g.fillStyle = `rgba(70,70,72,${0.25 + r() * 0.5})`; g.fillRect(x, y, 1 + r() * 2.5, 1 + r() * 5);
  }
  return tex(c, { aniso: 16 });
}

// Neutral, near-white detail texture; hue comes from terrain vertex colours.
export function groundDetail(kind, seed) {
  const S = 512, c = mk(S, S), g = c.getContext('2d'), r = mulberry32(seed);
  g.fillStyle = '#c9c9c9'; g.fillRect(0, 0, S, S);
  for (let i = 0; i < 160; i++) {
    const x = r() * S, y = r() * S, rad = 14 + r() * 70, dark = r() < 0.5;
    wrapDraw(S, S, x, y, rad, (X, Y) => {
      const gr = g.createRadialGradient(X, Y, 0, X, Y, rad);
      gr.addColorStop(0, dark ? 'rgba(0,0,0,0.16)' : 'rgba(255,255,255,0.16)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = gr; g.fillRect(X - rad, Y - rad, rad * 2, rad * 2);
    });
  }
  if (kind === 'grass') {
    g.lineCap = 'round';
    for (let i = 0; i < 9000; i++) {
      const x = r() * S, y = r() * S, l = 4 + r() * 9, a = -Math.PI / 2 + (r() - 0.5) * 1.3, v = 120 + r() * 135 | 0;
      g.strokeStyle = `rgba(${v},${v},${v * 0.92 | 0},0.5)`; g.lineWidth = 1 + r();
      wrapDraw(S, S, x, y, 12, (X, Y) => { g.beginPath(); g.moveTo(X, Y); g.lineTo(X + Math.cos(a) * l, Y + Math.sin(a) * l); g.stroke(); });
    }
  } else if (kind === 'sand') {
    for (let i = 0; i < 260; i++) {
      const y = r() * S, x = r() * S, len = 60 + r() * 160;
      g.strokeStyle = `rgba(${r() < 0.5 ? '255,255,255' : '0,0,0'},0.07)`; g.lineWidth = 2 + r() * 3;
      wrapDraw(S, S, x, y, len, (X, Y) => { g.beginPath(); g.moveTo(X, Y); g.quadraticCurveTo(X + len / 2, Y + (r() - 0.5) * 20, X + len, Y); g.stroke(); });
    }
    for (let i = 0; i < 500; i++) { const v = 110 + r() * 110 | 0; g.fillStyle = `rgba(${v},${v},${v},0.4)`; g.beginPath(); g.arc(r() * S, r() * S, 0.5 + r() * 1.4, 0, 7); g.fill(); }
  } else if (kind === 'concrete') {
    g.strokeStyle = 'rgba(0,0,0,0.3)'; g.lineWidth = 2;
    for (let k = 0; k <= S; k += 128) { g.beginPath(); g.moveTo(k, 0); g.lineTo(k, S); g.moveTo(0, k); g.lineTo(S, k); g.stroke(); }
    for (let i = 0; i < 60; i++) { g.fillStyle = `rgba(0,0,0,${0.03 + r() * 0.08})`; g.beginPath(); g.ellipse(r() * S, r() * S, 6 + r() * 40, 4 + r() * 18, r() * 3, 0, 7); g.fill(); }
  }
  const img = g.getImageData(0, 0, S, S), d = img.data;
  for (let p = 0; p < d.length; p += 4) { const n = (r() - 0.5) * 34; d[p] += n; d[p + 1] += n; d[p + 2] += n; }
  g.putImageData(img, 0, 0);
  return tex(c, { aniso: 8 });
}

export function glowTexture() {
  const S = 128, c = mk(S, S), g = c.getContext('2d');
  const gr = g.createRadialGradient(S / 2, S / 2, 0, S / 2, S / 2, S / 2);
  gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.25, 'rgba(255,255,255,0.55)');
  gr.addColorStop(0.6, 'rgba(255,255,255,0.14)'); gr.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = gr; g.fillRect(0, 0, S, S);
  return tex(c, { clamp: true });
}

export function blobShadow() {
  const S = 128, c = mk(S, S), g = c.getContext('2d');
  const gr = g.createRadialGradient(S / 2, S / 2, 0, S / 2, S / 2, S / 2);
  gr.addColorStop(0, 'rgba(0,0,0,0.85)'); gr.addColorStop(0.55, 'rgba(0,0,0,0.5)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
  g.fillStyle = gr; g.fillRect(0, 0, S, S);
  return tex(c, { clamp: true });
}

// ---------------------------------------------------------------- vegetation
const hsl = (h, s, l, a = 1) => `hsla(${h | 0},${s | 0}%,${l | 0}%,${a})`;

function leafCluster(g, cx, cy, rad, r, hue, sat, l0, l1, n) {
  for (let i = 0; i < n; i++) {
    const a = r() * 6.283, d = Math.sqrt(r()) * rad, x = cx + Math.cos(a) * d, y = cy + Math.sin(a) * d * 0.82;
    const up = clamp(0.5 - (y - cy) / rad * 0.55, 0, 1), l = lerp(l0, l1, clamp(up * 0.85 + (r() - 0.5) * 0.45, 0, 1));
    g.fillStyle = hsl(hue + (r() - 0.5) * 24, sat + (r() - 0.5) * 12, l);
    const s = rad * (0.1 + r() * 0.11);
    g.beginPath(); g.ellipse(x, y, s, s * 0.52, r() * 3.14, 0, 6.283); g.fill();
  }
}

// Foliage mass built from hundreds of small leaves, shaded from above.
function paintCrown(g, cx, cy, rx, ry, r, hue, sat, n, dome) {
  const cl = [];
  for (let i = 0; i < n; i++) {
    const a = r() * 6.283, d = Math.pow(r(), 0.55), bx = Math.cos(a) * d, by = Math.sin(a) * d;
    if (dome && by > 0.12) continue;
    cl.push([bx, by, r()]);
  }
  cl.sort((p, q) => (q[1] - q[2] * 0.7) - (p[1] - p[2] * 0.7));
  for (const [bx, by, q] of cl) {
    const light = clamp(0.5 - by * 0.5, 0, 1) * (0.45 + 0.55 * q);
    leafCluster(g, cx + bx * rx, cy + by * ry, rx * (0.15 + q * 0.13), r, hue, sat, lerp(5, 11, light), lerp(15, 39, light), 40);
  }
}

function paintPine(g, x0, y0, w, h, r, hue) {
  const cx = x0 + w / 2, base = y0 + h - 5, top = y0 + 8;
  g.fillStyle = '#35271d'; g.beginPath(); g.moveTo(cx - w * 0.03, base); g.lineTo(cx + w * 0.03, base); g.lineTo(cx + 1, top + h * 0.1); g.lineTo(cx - 1, top + h * 0.1); g.fill();
  g.lineCap = 'round';
  const tiers = 17;
  for (let pass = 0; pass < 2; pass++) for (let t = 0; t < tiers; t++) {
    const f = t / (tiers - 1), y = lerp(base - h * 0.15, top + h * 0.03, f), hw = lerp(w * 0.47, w * 0.045, Math.pow(f, 0.9)) * (0.82 + r() * 0.32);
    const nb = pass ? 5 : 7;
    for (let b = 0; b < nb; b++) {
      const side = (r() < 0.5 ? -1 : 1) * (0.2 + r() * 0.8), ex = cx + side * hw, ey = y + Math.abs(side) * h * 0.04 + r() * h * 0.012, sy = y - h * 0.028;
      const steps = 8 + ((Math.abs(side) * hw / 3) | 0);
      for (let k = 0; k <= steps; k++) {
        const u = k / steps, px = lerp(cx, ex, u), py = lerp(sy, ey, u) - Math.sin(u * 3.14) * h * 0.008, len = h * 0.021 * (1.25 - u * 0.5) * (0.5 + r());
        const light = pass ? clamp(0.3 + u * 0.5 + (r() - 0.5) * 0.45, 0, 1) : r() * 0.28;
        g.strokeStyle = hsl(hue + r() * 20, lerp(20, 33, light), lerp(5, 24, light)); g.lineWidth = 1.3 + r() * 1.7;
        g.beginPath(); g.moveTo(px, py); g.lineTo(px + (r() - 0.5) * len, py + len); g.stroke();
        g.beginPath(); g.moveTo(px, py); g.lineTo(px + (r() - 0.5) * len * 1.2, py - len * 0.35); g.stroke();
      }
    }
  }
}

function paintBroadleaf(g, x0, y0, w, h, r, hue, squat) {
  const cx = x0 + w / 2, by = y0 + h - 4;
  const ccy = y0 + h * (squat ? 0.47 : 0.4), rx = w * 0.4, ry = h * (squat ? 0.36 : 0.33);
  g.lineCap = 'round'; g.strokeStyle = '#392a1f';
  g.lineWidth = w * 0.055; g.beginPath(); g.moveTo(cx, by); g.quadraticCurveTo(cx + (r() - 0.5) * w * 0.1, (by + ccy) / 2, cx + (r() - 0.5) * w * 0.06, ccy); g.stroke();
  for (let i = 0; i < 6; i++) {
    g.lineWidth = w * (0.012 + r() * 0.014); g.beginPath(); g.moveTo(cx, ccy + ry * (0.2 + r() * 0.6));
    g.lineTo(cx + (r() - 0.5) * rx * 1.5, ccy - ry * r() * 0.5); g.stroke();
  }
  paintCrown(g, cx, ccy, rx, ry, r, hue, 34, squat ? 62 : 74, false);
}

function paintCactus(g, x0, y0, w, h, r) {
  const cx = x0 + w / 2, by = y0 + h + 12, tw = w * (0.15 + r() * 0.03);
  const tube = (xa, ya, xb, yb, wd) => {
    const vert = Math.abs(xa - xb) < 1, gr = vert ? g.createLinearGradient(xa - wd / 2, 0, xa + wd / 2, 0) : g.createLinearGradient(0, ya - wd / 2, 0, ya + wd / 2);
    gr.addColorStop(0, '#2c3d24'); gr.addColorStop(0.28, '#62804a'); gr.addColorStop(0.5, '#587444'); gr.addColorStop(1, '#27361f');
    g.strokeStyle = gr; g.lineWidth = wd; g.lineCap = 'round'; g.beginPath(); g.moveTo(xa, ya); g.lineTo(xb, yb); g.stroke();
    if (vert) for (let k = -2; k <= 2; k++) {
      const x = xa + k * wd * 0.19;
      g.strokeStyle = 'rgba(18,30,14,0.4)'; g.lineWidth = 1; g.beginPath(); g.moveTo(x, Math.min(ya, yb) - wd * 0.3); g.lineTo(x, Math.max(ya, yb)); g.stroke();
      g.fillStyle = 'rgba(232,226,190,0.55)';
      for (let y = Math.min(ya, yb) - wd * 0.25; y < Math.max(ya, yb); y += 7 + r() * 3) g.fillRect(x + 1, y, 1.4, 1.4);
    }
  };
  const arm = (s, yA, yT, k) => { const ax = cx + s * w * (0.24 + r() * 0.06); tube(cx, y0 + h * yA, ax, y0 + h * yA, tw * k * 0.9); tube(ax, y0 + h * yA, ax, y0 + h * yT, tw * k); };
  if (r() < 0.9) arm(-1, 0.52 + r() * 0.12, 0.28 + r() * 0.12, 0.7);
  if (r() < 0.8) arm(1, 0.42 + r() * 0.14, 0.2 + r() * 0.12, 0.66);
  tube(cx, by, cx, y0 + h * (0.08 + r() * 0.1) + tw / 2, tw);
}

function paintBush(g, x0, y0, w, h, r, hue, sat, dry) {
  const cx = x0 + w / 2, by = y0 + h - 3;
  g.lineCap = 'round';
  if (dry) {
    for (let i = 0; i < 26; i++) {
      const a = -Math.PI * (0.1 + r() * 0.8), l = h * (0.3 + r() * 0.5);
      g.strokeStyle = hsl(28, 22, 16 + r() * 12); g.lineWidth = 1.5 + r() * 2;
      g.beginPath(); g.moveTo(cx, by); g.quadraticCurveTo(cx + Math.cos(a) * l * 0.3, by + Math.sin(a) * l * 0.8, cx + Math.cos(a) * l * (w / h) * 0.85, by + Math.sin(a) * l); g.stroke();
    }
    for (let i = 0; i < 190; i++) {
      const a = -Math.PI * (0.06 + r() * 0.88), l = h * (0.35 + r() * 0.55), light = r();
      g.strokeStyle = hsl(hue + r() * 20, sat, lerp(18, 50, light)); g.lineWidth = 0.9 + r() * 1.5;
      const ex = cx + Math.cos(a) * l * (w / h) * 0.9, ey = by + Math.sin(a) * l;
      g.beginPath(); g.moveTo(cx + (r() - 0.5) * w * 0.14, by);
      g.quadraticCurveTo(cx + Math.cos(a) * l * 0.3, by + Math.sin(a) * l * 0.75, ex, ey); g.stroke();
    }
    return;
  }
  for (let i = 0; i < 9; i++) {
    g.strokeStyle = '#33261c'; g.lineWidth = 2 + r() * 2; const a = -Math.PI * (0.2 + r() * 0.6);
    g.beginPath(); g.moveTo(cx, by); g.lineTo(cx + Math.cos(a) * w * 0.3, by + Math.sin(a) * h * 0.5); g.stroke();
  }
  paintCrown(g, cx, by - h * 0.08, w * 0.42, h * 0.72, r, hue, sat, 110, true);
}

function paintPalm(g, x0, y0, w, h, r) {
  const q = (a, b, c, t) => (1 - t) * (1 - t) * a + 2 * (1 - t) * t * b + t * t * c;
  const bx = x0 + w * (0.42 + r() * 0.16), by = y0 + h - 4, tx = x0 + w * (0.4 + r() * 0.2), ty = y0 + h * 0.3;
  const mx = bx + (tx - bx) * 0.3 + (r() - 0.5) * w * 0.2;
  for (let i = 0; i <= 54; i++) {
    const t = i / 54, px = q(bx, mx, tx, t), py = lerp(by, ty, t), wd = lerp(w * 0.045, w * 0.026, t);
    g.fillStyle = i % 2 ? '#7c6449' : '#62503a';
    g.beginPath(); g.ellipse(px, py, wd, wd * 0.8, 0, 0, 7); g.fill();
  }
  g.lineCap = 'round';
  const nf = 15;
  for (let i = 0; i < nf; i++) {
    const a = -Math.PI * 0.5 + (i / (nf - 1) - 0.5) * Math.PI * 1.55 + (r() - 0.5) * 0.25;
    const len = w * (0.34 + r() * 0.12);
    const ex = tx + Math.cos(a) * len, ey = ty + Math.sin(a) * len * 0.7 + len * 0.42;
    const cx2 = tx + Math.cos(a) * len * 0.6, cy2 = ty + Math.sin(a) * len * 0.8 - len * 0.16;
    const light = 0.25 + r() * 0.6;
    const col = hsl(84 + r() * 26, 42, lerp(13, 36, light));
    g.strokeStyle = col; g.lineWidth = 1.6;
    for (let k = 1; k <= 26; k++) {
      const t = k / 26, px = q(tx, cx2, ex, t), py = q(ty, cy2, ey, t);
      const t2 = Math.min(1, t + 0.04), dx = q(tx, cx2, ex, t2) - px, dy = q(ty, cy2, ey, t2) - py, dl = Math.hypot(dx, dy) || 1;
      const nx = -dy / dl, ny = dx / dl, L = len * 0.2 * Math.pow(Math.sin(Math.PI * (0.08 + t * 0.9)), 0.6) + 2;
      for (const s of [-1, 1]) {
        g.beginPath(); g.moveTo(px, py);
        g.lineTo(px + nx * L * s * 0.75 + dx / dl * L * 0.45, py + ny * L * s * 0.75 + dy / dl * L * 0.45 + L * 0.3); g.stroke();
      }
    }
    g.lineWidth = 2.4; g.strokeStyle = hsl(70, 30, 20);
    g.beginPath(); g.moveTo(tx, ty); g.quadraticCurveTo(cx2, cy2, ex, ey); g.stroke();
  }
  g.fillStyle = '#2f2418';
  for (let i = 0; i < 4; i++) { g.beginPath(); g.arc(tx + (r() - 0.5) * w * 0.07, ty + w * 0.02 + r() * w * 0.03, w * 0.022, 0, 7); g.fill(); }
}

function paintGrassTuft(g, x0, y0, w, h, r, hue, sat) {
  const by = y0 + h - 2; g.lineCap = 'round';
  for (let i = 0; i < 260; i++) {
    const bx = x0 + w * (0.08 + r() * 0.84), l = h * (0.3 + r() * 0.65), lean = (r() - 0.5) * w * 0.3, light = r();
    g.strokeStyle = hsl(hue + r() * 24, sat, lerp(16, 46, light)); g.lineWidth = 1.2 + r() * 1.6;
    g.beginPath(); g.moveTo(bx, by); g.quadraticCurveTo(bx + lean * 0.3, by - l * 0.6, bx + lean, by - l); g.stroke();
  }
}

// Atlas layout (1024x1024): four tall cells on top, eight square cells below.
export const VEG_CELLS = [];
for (let i = 0; i < 4; i++) VEG_CELLS.push({ x: i * 256, y: 0, w: 256, h: 512 });
for (let j = 0; j < 2; j++) for (let i = 0; i < 4; i++) VEG_CELLS.push({ x: i * 256, y: 512 + j * 256, w: 256, h: 256 });

export function vegetationAtlas(biome, seed, size = 1024) {
  const c = mk(size, size), g = c.getContext('2d'), r = mulberry32(seed);
  g.scale(size / 1024, size / 1024);          // painters work in 1024 space; larger canvases just get sharper
  const cell = (i, fn) => {
    const q = VEG_CELLS[i], m = 6;
    g.save(); g.beginPath(); g.rect(q.x + 2, q.y + 2, q.w - 4, q.h - 4); g.clip();
    fn(q.x + m, q.y + m, q.w - m * 2, q.h - m * 2); g.restore();
  };
  if (biome === 'forest') {
    for (let i = 0; i < 4; i++) cell(i, (x, y, w, h) => paintPine(g, x, y, w, h, r, 96 + i * 8));
    for (let i = 4; i < 7; i++) cell(i, (x, y, w, h) => paintBroadleaf(g, x, y, w, h, r, 78 + i * 5, true));
    cell(7, (x, y, w, h) => paintBush(g, x, y, w, h, r, 30, 40, true));
    for (let i = 8; i < 10; i++) cell(i, (x, y, w, h) => paintBush(g, x, y, w, h, r, 92, 42, false));
    for (let i = 10; i < 12; i++) cell(i, (x, y, w, h) => paintGrassTuft(g, x, y, w, h, r, 76, 40));
  } else if (biome === 'coast') {
    for (let i = 0; i < 3; i++) cell(i, (x, y, w, h) => paintPalm(g, x, y, w, h, r));
    cell(3, (x, y, w, h) => paintPine(g, x, y, w, h, r, 88));
    for (let i = 4; i < 6; i++) cell(i, (x, y, w, h) => paintBroadleaf(g, x, y, w, h, r, 72 + i * 4, true));
    for (let i = 6; i < 9; i++) cell(i, (x, y, w, h) => paintBush(g, x, y, w, h, r, 84 + i * 4, 26, false));
    cell(9, (x, y, w, h) => paintBush(g, x, y, w, h, r, 44, 30, true));
    for (let i = 10; i < 12; i++) cell(i, (x, y, w, h) => paintGrassTuft(g, x, y, w, h, r, 58, 32));
  } else if (biome === 'desert') {
    for (let i = 0; i < 4; i++) cell(i, (x, y, w, h) => paintCactus(g, x, y, w, h, r));
    for (let i = 4; i < 8; i++) cell(i, (x, y, w, h) => paintBush(g, x, y, w, h, r, 40 + i * 4, 30, true));
    for (let i = 8; i < 10; i++) cell(i, (x, y, w, h) => paintBush(g, x, y, w, h, r, 66, 22, false));
    for (let i = 10; i < 12; i++) cell(i, (x, y, w, h) => paintGrassTuft(g, x, y, w, h, r, 44, 34));
  } else {
    for (let i = 0; i < 4; i++) cell(i, (x, y, w, h) => paintBroadleaf(g, x, y, w, h, r, 100, false));
    for (let i = 4; i < 12; i++) cell(i, (x, y, w, h) => paintBush(g, x, y, w, h, r, 100, 30, false));
  }
  const t = tex(c, { clamp: true, aniso: 4 });
  return t;
}

// ------------------------------------------------------------------- city
export function facade(seed, style) {
  const S = 512, cm = mk(S, S), ce = mk(S, S), g = cm.getContext('2d'), e = ce.getContext('2d'), r = mulberry32(seed);
  const wall = style ? [58, 62, 70] : [86, 80, 74];
  g.fillStyle = `rgb(${wall})`; g.fillRect(0, 0, S, S);
  for (let i = 0; i < 3000; i++) { g.fillStyle = `rgba(${r() < 0.5 ? '0,0,0' : '255,255,255'},${r() * 0.06})`; g.fillRect(r() * S, r() * S, 2 + r() * 6, 2 + r() * 14); }
  e.fillStyle = '#000'; e.fillRect(0, 0, S, S);
  const N = 8, cs = S / N;
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
    const mxm = style ? 5 : 11, mym = style ? 7 : 13;
    const x = i * cs + mxm, y = j * cs + mym, w = cs - mxm * 2, h = cs - mym * 2;
    const gr = g.createLinearGradient(x, y, x + w, y + h);
    gr.addColorStop(0, '#1c2733'); gr.addColorStop(1, '#0b1017');
    g.fillStyle = gr; g.fillRect(x, y, w, h);
    g.fillStyle = 'rgba(160,190,220,0.08)'; g.fillRect(x, y, w * 0.4, h);
    const q = r();
    if (q < 0.34) {
      const warm = r() < 0.68, b = 0.45 + r() * 0.55;
      const cA = warm ? [255, 205 + r() * 30, 130 + r() * 50] : [170 + r() * 40, 215, 255];
      const hh = r() < 0.25 ? h * (0.35 + r() * 0.4) : h;
      const gg = e.createLinearGradient(x, y, x, y + hh);
      gg.addColorStop(0, `rgb(${cA.map(v => v * b | 0)})`); gg.addColorStop(1, `rgb(${cA.map(v => v * b * 0.6 | 0)})`);
      e.fillStyle = gg; e.fillRect(x, y + (h - hh), w, hh);
      e.fillStyle = 'rgba(0,0,0,0.35)';
      if (r() < 0.5) e.fillRect(x + w * (0.2 + r() * 0.5), y + h * 0.45, w * 0.18, h * 0.55);
      g.fillStyle = `rgba(${cA.map(v => v | 0)},0.55)`; g.fillRect(x, y + (h - hh), w, hh);
    }
    g.strokeStyle = 'rgba(0,0,0,0.5)'; g.lineWidth = 1.5; g.strokeRect(x, y, w, h);
    if (!style) { g.beginPath(); g.moveTo(x + w / 2, y); g.lineTo(x + w / 2, y + h); g.stroke(); }
  }
  return { map: tex(cm, { aniso: 8 }), emissive: tex(ce, { aniso: 8 }) };
}

const NEON_WORDS = ['HOTEL', 'BAR', 'ARCADE', 'RAMEN', 'OPEN 24H', 'CLUB', 'TAXI', 'DINER', 'KARAOKE', 'MOTEL', 'TATTOO', 'PAWN'];
const NEON_COLS = ['#ff2d95', '#22e6ff', '#ffb020', '#9b5cff', '#3dff7a', '#ff4b2b'];
export const NEON_CELLS = 12;
export function neonAtlas() {
  const c = mk(1024, 768), g = c.getContext('2d');
  g.fillStyle = '#050507'; g.fillRect(0, 0, 1024, 768);
  for (let i = 0; i < NEON_CELLS; i++) {
    const x = (i % 3) * 341.33, y = (i / 3 | 0) * 192, w = 341.33, h = 192, col = NEON_COLS[i % NEON_COLS.length];
    g.fillStyle = '#08080b'; g.fillRect(x + 4, y + 4, w - 8, h - 8);
    g.strokeStyle = col; g.lineWidth = 6; g.shadowColor = col; g.shadowBlur = 22;
    g.strokeRect(x + 16, y + 16, w - 32, h - 32);
    g.font = `italic 900 ${NEON_WORDS[i].length > 6 ? 58 : 82}px "Arial Black", Impact, sans-serif`;
    g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillStyle = '#fff'; g.fillText(NEON_WORDS[i], x + w / 2, y + h / 2 + 4);
    g.shadowBlur = 0;
    g.globalAlpha = 0.55; g.fillStyle = col; g.fillText(NEON_WORDS[i], x + w / 2, y + h / 2 + 4); g.globalAlpha = 1;
  }
  return tex(c, { clamp: true, aniso: 8 });
}

// ------------------------------------------------------------ signs/banners
const ADS = [
  ['NITROX', 'ENERGY · NO BRAKES', '#101418', '#ffd400'], ['MOTEL 77', 'VACANCY · NEXT EXIT', '#7a1420', '#ffe9c9'],
  ['KESTREL', 'MOTORCYCLES', '#0d2a52', '#ffffff'], ['BIG AL’S', 'DINER · OPEN LATE', '#f2e6cf', '#b8231c'],
  ['SUNSET', 'SURF COMPANY', '#ff7a3d', '#1b1b3a'], ['GRIT', 'TIRE & CHAIN', '#1c1c1c', '#ff5a1f'],
];
// Atlas: 2 chevrons + start + finish on the top row, six billboards below.
export function signAtlas() {
  const c = mk(1024, 1024), g = c.getContext('2d');
  g.fillStyle = '#222'; g.fillRect(0, 0, 1024, 1024);
  for (let k = 0; k < 2; k++) {
    const x = k * 128;
    g.fillStyle = '#f4c20d'; g.fillRect(x, 0, 128, 128);
    g.strokeStyle = '#111'; g.lineWidth = 6; g.strokeRect(x + 5, 5, 118, 118);
    g.fillStyle = '#111'; g.beginPath();
    const d = k ? 1 : -1, cx = x + 64;
    g.moveTo(cx - d * 34, 22); g.lineTo(cx - d * 4, 22); g.lineTo(cx + d * 34, 64); g.lineTo(cx - d * 4, 106); g.lineTo(cx - d * 34, 106); g.lineTo(cx + d * 4, 64);
    g.closePath(); g.fill();
  }
  // speed limit roundel and bend warning
  g.fillStyle = '#f4f4f0'; g.beginPath(); g.arc(320, 64, 60, 0, 7); g.fill();
  g.strokeStyle = '#c8141c'; g.lineWidth = 13; g.beginPath(); g.arc(320, 64, 52, 0, 7); g.stroke();
  g.fillStyle = '#111'; g.font = '900 58px Arial, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText('80', 320, 68);
  g.fillStyle = '#f4f4f0'; g.beginPath(); g.moveTo(448, 6); g.lineTo(508, 118); g.lineTo(388, 118); g.closePath(); g.fill();
  g.strokeStyle = '#c8141c'; g.lineWidth = 10; g.lineJoin = 'round'; g.stroke();
  g.strokeStyle = '#111'; g.lineWidth = 9; g.beginPath(); g.moveTo(432, 104); g.bezierCurveTo(432, 70, 466, 84, 462, 46); g.stroke();
  for (let k = 0; k < 2; k++) {
    const y = 128 + k * 96;
    for (let i = 0; i < 32; i++) for (let j = 0; j < 3; j++) { g.fillStyle = (i + j) % 2 ? '#f5f5f5' : '#0c0c0c'; g.fillRect(i * 32, y + j * 32, 32, 32); }
    g.fillStyle = k ? '#b3161b' : '#0f6b2c'; g.fillRect(312, y + 6, 400, 84);
    g.font = 'italic 900 78px "Arial Black", Impact, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillStyle = '#fff'; g.fillText(k ? 'FINISH' : 'START', 512, y + 52);
  }
  for (let i = 0; i < 6; i++) {
    const x = (i % 2) * 512, y = 352 + (i / 2 | 0) * 224, a = ADS[i];
    const gr = g.createLinearGradient(x, y, x + 512, y + 224);
    gr.addColorStop(0, a[2]); gr.addColorStop(1, '#000');
    g.fillStyle = a[2]; g.fillRect(x, y, 512, 224);
    g.globalAlpha = 0.25; g.fillStyle = gr; g.fillRect(x, y, 512, 224); g.globalAlpha = 1;
    g.fillStyle = a[3]; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.font = 'italic 900 104px "Arial Black", Impact, sans-serif'; g.fillText(a[0], x + 256, y + 88, 470);
    g.font = '700 34px Arial, sans-serif'; g.fillText(a[1], x + 256, y + 172, 470);
    g.strokeStyle = a[3]; g.lineWidth = 5; g.strokeRect(x + 12, y + 12, 488, 200);
  }
  return tex(c, { clamp: true, aniso: 8 });
}
export const SIGN_UV = {
  chevL: [0, 0, 128, 128], chevR: [128, 0, 128, 128], start: [0, 128, 1024, 96], finish: [0, 224, 1024, 96],
  limit: [256, 0, 128, 128], bend: [384, 0, 128, 128], checker: [0, 128, 288, 96],
  ad: (i) => [(i % 2) * 512, 352 + (i / 2 | 0) * 224, 512, 224],
};

// Hazy layered ridge lines wrapped around the horizon.
export function backdrop(colors, seed, kind) {
  const W = 2048, H = 256, c = mk(W, H), g = c.getContext('2d');
  for (let L = 0; L < colors.length; L++) {
    const r = mulberry32(seed + L * 31), waves = [];
    for (let i = 0; i < 9; i++) waves.push([1 + (r() * (4 + i * 3) | 0), r() * 6.283, Math.pow(0.62, i)]);
    const baseY = H * (0.42 + L * 0.17), amp = H * (0.2 - L * 0.045);
    g.fillStyle = colors[L]; g.beginPath(); g.moveTo(0, H);
    for (let x = 0; x <= W; x += 4) {
      let s = 0; for (const w of waves) s += w[2] * Math.sin(6.2831853 * w[0] * x / W + w[1]);
      const ridge = kind === 'mesa' ? Math.round(s * 2.2) / 2.2 : s;
      g.lineTo(x, baseY - ridge * amp * 0.5 - amp * 0.3);
    }
    g.lineTo(W, H); g.closePath(); g.fill();
  }
  const t = tex(c, { aniso: 4 }); t.wrapT = THREE.ClampToEdgeWrapping;
  return t;
}

// Distant skyline for the night city.
export function skyline(seed) {
  const W = 2048, H = 256, c = mk(W, H), g = c.getContext('2d'), r = mulberry32(seed);
  for (let L = 0; L < 2; L++) {
    let x = 0;
    while (x < W) {
      const w = 18 + r() * 46, h = (L ? 40 : 70) + Math.pow(r(), 2.2) * (L ? 110 : 170);
      g.fillStyle = L ? '#0b0a12' : '#15121e'; g.fillRect(x, H - h, w, h);
      for (let wy = H - h + 5; wy < H - 6; wy += 7) for (let wx = x + 3; wx < x + w - 4; wx += 6) {
        if (r() < (L ? 0.26 : 0.16)) { g.fillStyle = r() < 0.7 ? `rgba(255,${190 + r() * 40 | 0},120,${0.5 + r() * 0.5})` : 'rgba(170,215,255,0.8)'; g.fillRect(wx, wy, 3, 3); }
      }
      if (r() < 0.16) { g.fillStyle = '#ff3030'; g.fillRect(x + w / 2, H - h - 5, 2, 2); }
      x += w + r() * 5;
    }
  }
  const t = tex(c, { aniso: 4 }); t.wrapT = THREE.ClampToEdgeWrapping;
  return t;
}

// ------------------------------------------------------------- race day
const pick = (r, a) => a[(r() * a.length) | 0];
function paintPerson(g, x0, y0, w, h, r) {
  const cx = x0 + w / 2, H = h * (0.8 + r() * 0.16), top = y0 + h - H - 2;
  const skin = pick(r, ['#f1c9a5', '#dba77c', '#bd7f55', '#8c5c3c', '#6b432a', '#e9b996']);
  const shirt = hsl(r() * 360, 35 + r() * 50, 28 + r() * 45), pants = pick(r, ['#1f2a44', '#2b2b2e', '#4a4f5a', '#3b4a2f', '#5b4a3a', '#20242c', '#6a6f7a']);
  g.fillStyle = pants;
  g.fillRect(cx - H * 0.08, top + H * 0.52, H * 0.07, H * 0.44); g.fillRect(cx + H * 0.01, top + H * 0.52, H * 0.07, H * 0.44);
  g.fillStyle = '#121214'; g.fillRect(cx - H * 0.09, top + H * 0.955, H * 0.09, H * 0.04); g.fillRect(cx + H * 0.005, top + H * 0.955, H * 0.09, H * 0.04);
  g.fillStyle = shirt; g.beginPath(); g.roundRect(cx - H * 0.115, top + H * 0.17, H * 0.23, H * 0.39, H * 0.045); g.fill();
  g.lineCap = 'round'; g.lineWidth = H * 0.052;
  const sleeve = r() < 0.55 ? shirt : skin;
  for (const sg of [-1, 1]) {
    const up = r() < 0.28, hx = cx + sg * H * (up ? 0.2 : 0.15), hy = top + H * (up ? 0.02 : 0.5);
    g.strokeStyle = sleeve; g.beginPath(); g.moveTo(cx + sg * H * 0.11, top + H * 0.21); g.lineTo(hx, hy); g.stroke();
    g.fillStyle = skin; g.beginPath(); g.arc(hx, hy, H * 0.028, 0, 7); g.fill();
    if (up && r() < 0.4) {
      g.strokeStyle = '#d8d8d8'; g.lineWidth = 2; g.beginPath(); g.moveTo(hx, hy); g.lineTo(hx + sg * H * 0.04, hy - H * 0.2); g.stroke(); g.lineWidth = H * 0.052;
      g.fillStyle = hsl(r() * 360, 80, 50); g.fillRect(hx + sg * H * 0.04 + (sg < 0 ? -H * 0.14 : 0), hy - H * 0.2, H * 0.14, H * 0.09);
    }
  }
  g.fillStyle = skin; g.fillRect(cx - H * 0.024, top + H * 0.125, H * 0.048, H * 0.06);
  g.beginPath(); g.arc(cx, top + H * 0.085, H * 0.066, 0, 7); g.fill();
  g.fillStyle = r() < 0.35 ? hsl(r() * 360, 60, 42) : pick(r, ['#1b1410', '#3a2a1c', '#111', '#6b5a48', '#c9b79a']);
  g.beginPath(); g.arc(cx, top + H * 0.075, H * 0.07, Math.PI, 0); g.fill();
  g.globalCompositeOperation = 'source-atop';
  const gr = g.createLinearGradient(0, top, 0, top + H);
  gr.addColorStop(0, 'rgba(255,255,255,0.08)'); gr.addColorStop(1, 'rgba(0,0,0,0.3)');
  g.fillStyle = gr; g.fillRect(x0, y0, w, h);
  g.globalCompositeOperation = 'source-over';
}

// 16 spectators in a 1024x512 atlas (8 columns, 2 rows).
export const CROWD_N = 16;
export function crowdAtlas(seed) {
  const c = mk(1024, 512), g = c.getContext('2d'), r = mulberry32(seed);
  for (let i = 0; i < CROWD_N; i++) {
    const x = (i % 8) * 128, y = (i / 8 | 0) * 256;
    g.save(); g.beginPath(); g.rect(x + 2, y + 2, 124, 252); g.clip(); paintPerson(g, x + 6, y + 6, 116, 244, r); g.restore();
  }
  return tex(c, { clamp: true, aniso: 4 });
}
export const crowdUV = (i) => { const x = (i % 8) * 128, y = (i / 8 | 0) * 256; return [(x + 3) / 1024, 1 - (y + 253) / 512, (x + 125) / 1024, 1 - (y + 3) / 512]; };

const BOARDS = [
  ['NITROX', '#101418', '#ffd400'], ['KESTREL', '#0d2a52', '#ffffff'], ['GRIT TYRES', '#1c1c1c', '#ff5a1f'], ['REDLINE', '#c21a12', '#ffffff'],
  ['APEX OILS', '#f4c20d', '#111111'], ['VOLT', '#14a37a', '#ffffff'], ['TORQUE', '#ffffff', '#1a2f8f'], ['HALO BRAKES', '#5b2a86', '#ffe9c9'],
];
// Eight trackside advertising boards (512x128 each).
export function bannerAtlas() {
  const c = mk(1024, 512), g = c.getContext('2d');
  for (let i = 0; i < 8; i++) {
    const x = (i % 2) * 512, y = (i / 2 | 0) * 128, b = BOARDS[i];
    g.fillStyle = b[1]; g.fillRect(x, y, 512, 128);
    g.fillStyle = 'rgba(0,0,0,0.14)'; g.fillRect(x, y + 104, 512, 24);
    g.fillStyle = b[2]; g.textAlign = 'center'; g.textBaseline = 'middle'; g.font = 'italic 900 84px "Arial Black", Impact, sans-serif';
    g.fillText(b[0], x + 256, y + 60, 440);
    g.fillRect(x + 18, y + 108, 476, 6);
  }
  return tex(c, { clamp: true, aniso: 8 });
}
export const bannerUV = (i) => { const x = (i % 2) * 512, y = (i / 2 | 0) * 128; return [x / 1024, 1 - (y + 128) / 512, (x + 512) / 1024, 1 - y / 512]; };

// Name and number worn on a rider's back.
export function backPatch(name, number, ink) {
  const c = mk(128, 128), g = c.getContext('2d');
  g.clearRect(0, 0, 128, 128);
  g.fillStyle = ink; g.textAlign = 'center'; g.textBaseline = 'middle';
  g.font = '900 30px "Arial Black", Impact, sans-serif'; g.fillText(name.toUpperCase(), 64, 22, 120);
  g.font = 'italic 900 92px "Arial Black", Impact, sans-serif'; g.fillText(String(number), 62, 84, 122);
  return tex(c, { clamp: true, aniso: 4 });
}
