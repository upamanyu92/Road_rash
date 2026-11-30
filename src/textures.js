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

// Asphalt for one 11 m x 24 m tile (u across the paved width, v along the road). Returns the colour map,
// a roughness map (R = dry roughness, G = roughness when the road is wet) and, on High/Ultra, a normal
// map derived from a painted height field. Layers, bottom to top: base and blotches, polished wheel paths and
// a rubber line down each lane centre, tar patches, sealed cracks, braking rubber, paving seams, multi-scale
// aggregate, a gravel crumble along both edges, then chipped, faded lane paint. In the wet the G channel
// drops to a water film in the ruts and mirror-smooth puddles.
// o: { normal: bool, rough: px, edge: [r,g,b] gravel colour (0-1) }
export function asphaltSet(seed, wet, size = 1024, o = {}) {
  const W = 1024, hi = !!o.normal, rs = o.rough || 512, hs = hi ? Math.min(1024, size) : 0;
  const edgeC = (o.edge || [0.5, 0.46, 0.4]).map((v) => Math.round(clamp(v, 0, 1) * 255));
  const r = mulberry32(seed), mW = W / 11;
  const col = mk(size, size), g = col.getContext('2d');
  const rc = mk(rs, rs), gr = rc.getContext('2d');
  const hc = hs ? mk(hs, hs) : null, gh = hc ? hc.getContext('2d') : null;
  g.scale(size / W, size / W); gr.scale(rs / W, rs / W);
  if (gh) { gh.scale(hs / W, hs / W); gh.fillStyle = '#000'; gh.fillRect(0, 0, W, W); gh.globalCompositeOperation = 'lighter'; }
  const RC = (dry, wv) => `rgb(${Math.round(dry * 255)},${Math.round(wv * 255)},0)`;
  const MASK = { crack: 'rgb(255,0,0)', paint: 'rgb(0,255,0)', rut: 'rgb(0,0,255)' };
  // run one drawing routine on the colour, roughness and height-mask canvases with their own styles
  const draw = (colour, dry, wv, mask, fn) => {
    g.fillStyle = g.strokeStyle = colour; fn(g);
    gr.fillStyle = gr.strokeStyle = RC(dry, wv); fn(gr);
    if (gh && mask) { gh.fillStyle = gh.strokeStyle = MASK[mask]; fn(gh); }
  };
  const bandX = [0.25 - 0.072, 0.25 + 0.072, 0.75 - 0.072, 0.75 + 0.072], centreX = [0.25, 0.75];

  draw(wet ? '#232427' : '#4a4a4c', 0.9, 0.52, null, (c) => c.fillRect(0, 0, W, W));
  for (let i = 0; i < 90; i++) {
    const x = r() * W, y = r() * W, rad = 40 + r() * 170, dark = r() < 0.55;
    wrapDraw(W, W, x, y, rad, (X, Y) => {
      const gd = g.createRadialGradient(X, Y, 0, X, Y, rad);
      gd.addColorStop(0, dark ? 'rgba(0,0,0,0.12)' : 'rgba(255,255,255,0.055)'); gd.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = gd; g.fillRect(X - rad, Y - rad, rad * 2, rad * 2);
    });
  }
  // polished wheel paths (cars) and the rubber/oil line down each lane centre (bikes)
  const band = (c, x, half, a, rgb) => { const gd = c.createLinearGradient(x - half, 0, x + half, 0); gd.addColorStop(0, `rgba(${rgb},0)`); gd.addColorStop(0.5, `rgba(${rgb},${a})`); gd.addColorStop(1, `rgba(${rgb},0)`); c.fillStyle = gd; c.fillRect(x - half, 0, half * 2, W); };
  for (const u of bandX) {
    band(g, u * W, 56, wet ? 0.22 : 0.17, '0,0,0'); band(gr, u * W, 50, 0.95, `${Math.round(0.74 * 255)},${Math.round(0.2 * 255)},0`);
    if (gh) band(gh, u * W, 50, 0.9, '0,0,255');
  }
  for (const u of centreX) {
    band(g, u * W, 26, wet ? 0.3 : 0.24, '6,6,7'); band(gr, u * W, 24, 0.95, `${Math.round(0.66 * 255)},${Math.round(0.14 * 255)},0`);
    if (gh) band(gh, u * W, 24, 0.9, '0,0,255');
  }
  // long, faint streaks inside the wheel paths
  g.lineCap = 'round';
  for (let i = 0; i < 160; i++) {
    const u = (r() < 0.5 ? centreX : bandX)[(r() * (r() < 0.5 ? 2 : 4)) | 0] || 0.25, x = u * W + (r() - 0.5) * 70, y0 = r() * W, len = 60 + r() * 260;
    g.strokeStyle = r() < 0.5 ? 'rgba(0,0,0,0.07)' : 'rgba(255,255,255,0.025)'; g.lineWidth = 1 + r() * 2.2;
    g.beginPath(); g.moveTo(x, y0); g.lineTo(x + (r() - 0.5) * 6, y0 + len); g.stroke();
  }
  // tar patches
  for (let i = 0; i < 5; i++) {
    const w = 70 + r() * 160, h = 90 + r() * 260, x = 40 + r() * (W - w - 80), y = 20 + r() * (W - h - 40);
    draw('rgba(18,18,20,0.26)', 0.66, 0.34, null, (c) => c.fillRect(x, y, w, h));
    draw('rgba(8,8,9,0.5)', 0.6, 0.3, 'crack', (c) => { c.lineWidth = 3; c.strokeRect(x, y, w, h); });
  }
  // cracks sealed with tar: a dark glossy core inside a faint halo of old sealant
  const cracks = [];
  for (let i = 0; i < 22; i++) {
    let x = r() * W, y = 30 + r() * (W - 300), a = Math.PI / 2 + (r() - 0.5) * 1.2; const pts = [[x, y]], n = 14 + (r() * 34 | 0);
    for (let k = 0; k < n; k++) { a += (r() - 0.5) * 0.9; x += Math.cos(a) * 8; y += Math.sin(a) * 8; if (y > W - 12) break; pts.push([x, y]); }
    cracks.push({ pts, sealed: i % 3 === 0, w: i % 3 ? 1 + r() * 1.3 : 3 + r() * 2 });
  }
  g.lineJoin = gr.lineJoin = 'round';
  for (const k of cracks) {
    const path = (c) => { c.beginPath(); c.moveTo(k.pts[0][0], k.pts[0][1]); for (let j = 1; j < k.pts.length; j++) c.lineTo(k.pts[j][0], k.pts[j][1]); c.stroke(); };
    if (k.sealed) draw('rgba(30,30,32,0.35)', 0.58, 0.3, null, (c) => { c.lineWidth = k.w + 4; path(c); });
    draw(k.sealed ? 'rgba(6,6,7,0.88)' : 'rgba(12,12,13,0.7)', k.sealed ? 0.48 : 0.9, k.sealed ? 0.22 : 0.5, 'crack', (c) => { c.lineWidth = k.w; path(c); });
  }
  // rubber laid down by braking tyres, and transverse paving seams
  for (let i = 0; i < 9; i++) {
    const lane = r() < 0.5 ? 0.25 : 0.75, x = (lane + (r() - 0.5) * 0.2) * W, y0 = r() * W * 0.6, len = 120 + r() * 300, bend = (r() - 0.5) * 50;
    for (const off of [-9, 9]) {
      const lw = 7 + r() * 4, al = 0.16 + r() * 0.16;
      draw(`rgba(8,8,9,${al})`, 0.78, 0.2, 'rut', (c) => { c.lineWidth = lw; c.beginPath(); c.moveTo(x + off, y0); c.quadraticCurveTo(x + off + bend, y0 + len / 2, x + off + bend * 1.6, y0 + len); c.stroke(); });
    }
  }
  for (const y of [W * 0.27, W * 0.77]) { const dy = (r() - 0.5) * 6; draw('rgba(10,10,11,0.5)', 0.8, 0.45, 'crack', (c) => { c.lineWidth = 2.2; c.beginPath(); c.moveTo(0, y); c.lineTo(W, y + dy); c.stroke(); }); }
  // aggregate, coarse: loose stones standing proud of the binder (also bumps in the height field)
  const stones = [];
  for (let i = 0; i < 9000; i++) {
    const x = r() * W, y = r() * W, rad = 0.8 + r() * r() * 2.2, v = r();
    stones.push([x, y, rad, v]);
    g.fillStyle = v < 0.5 ? `rgba(${150 + r() * 70 | 0},${150 + r() * 60 | 0},${150 + r() * 60 | 0},0.20)` : 'rgba(10,10,12,0.22)';
    g.beginPath(); g.arc(x, y, rad, 0, 6.3); g.fill();
  }
  // fine aggregate (per device pixel, so it stays crisp at any size)
  { const img = g.getImageData(0, 0, size, size), d = img.data;
    for (let p = 0; p < d.length; p += 4) {
      let n = (r() - 0.5) * 24; const q = r();
      if (q < 0.03) n += 18 + r() * 34; else if (q < 0.06) n -= 20;
      d[p] += n; d[p + 1] += n; d[p + 2] += n * 1.03;
    }
    g.putImageData(img, 0, 0); }
  // gravel crumble along both edges: the surface frays into the shoulder instead of ending in a straight seam
  { const ew = W * 0.045;
    for (const side of [0, 1]) {
      const x0 = side ? W - ew : 0, gd = g.createLinearGradient(side ? W : 0, 0, side ? W - ew : ew, 0);
      gd.addColorStop(0, `rgba(${edgeC},0.78)`); gd.addColorStop(1, `rgba(${edgeC},0)`);
      g.fillStyle = gd; g.fillRect(x0, 0, ew, W);
      draw(`rgba(${edgeC},0.9)`, 0.98, 0.9, null, (c) => { const gd2 = c.createLinearGradient(side ? W : 0, 0, side ? W - ew : ew, 0); gd2.addColorStop(0, c === gr ? RC(0.98, 0.9) : `rgba(${edgeC},0.6)`); gd2.addColorStop(1, c === gr ? 'rgba(0,0,0,0)' : `rgba(${edgeC},0)`); c.fillStyle = gd2; c.fillRect(x0, 0, ew, W); });
      for (let i = 0; i < 2600; i++) {
        const f = r() * r(), x = side ? W - f * ew * 1.7 : f * ew * 1.7, y = r() * W, rad = 0.8 + r() * 2.4, v = (0.55 + r() * 0.5);
        g.fillStyle = `rgba(${edgeC[0] * v | 0},${edgeC[1] * v | 0},${edgeC[2] * v | 0},${0.85 - f * 0.5})`; g.beginPath(); g.arc(x, y, rad, 0, 6.3); g.fill();
        stones.push([x, y, rad * 1.2, 1]);
      }
    } }
  // lane paint on its own layer so it can be chipped, scuffed and faded before it goes on the road
  const pc = mk(size, size), pg = pc.getContext('2d'); pg.scale(size / W, size / W);
  const paintLine = (u, wm, colour, y0, y1) => { pg.fillStyle = colour; pg.fillRect(u * W - wm * mW / 2, y0, wm * mW, y1 - y0); };
  const white = wet ? 'rgba(225,228,232,0.9)' : 'rgba(232,230,220,0.9)', yel = wet ? 'rgba(235,190,50,0.92)' : 'rgba(238,186,44,0.93)', dash = W * 4 / 24;
  paintLine(0.42 / 11, 0.16, white, 0, W); paintLine(1 - 0.42 / 11, 0.16, white, 0, W);
  paintLine(0.5, 0.16, yel, 0, dash); paintLine(0.5, 0.16, yel, W / 2, W / 2 + dash);
  { const pf = waveField(128, seed + 5, 34, 9, 0.9), pf2 = waveField(64, seed + 6, 22, 5, 0.7), img = pg.getImageData(0, 0, size, size), d = img.data, k = 128 / size, k2 = 64 / size;
    const rr = mulberry32(seed + 77);
    for (let y = 0; y < size; y++) { const sy = y * k, yy = sy | 0, fy = sy - yy, sy2 = (y * k2) | 0;
      for (let x = 0; x < size; x++) { const p = (y * size + x) * 4; if (!d[p + 3]) continue;
        const sx = x * k, xx = sx | 0, fx = sx - xx, a = pf[(yy & 127) * 128 + (xx & 127)], b = pf[(yy & 127) * 128 + ((xx + 1) & 127)], c2 = pf[((yy + 1) & 127) * 128 + (xx & 127)], d2 = pf[((yy + 1) & 127) * 128 + ((xx + 1) & 127)];
        const n = (a * (1 - fx) + b * fx) * (1 - fy) + (c2 * (1 - fx) + d2 * fx) * fy, m = pf2[(sy2 & 63) * 64 + (((x * k2) | 0) & 63)];
        // worn where the field is high, scuffed in streaks along the road, speckled everywhere
        let wear = clamp((n - 0.5) * 3.2, 0, 1) * 0.85 + (m > 0.62 ? 0.25 : 0) + (rr() < 0.07 ? 0.7 : 0) + 0.12;
        d[p + 3] = d[p + 3] * clamp(1 - wear, 0, 1);
        const dirt = 1 - 0.28 * clamp((n - 0.35) * 2, 0, 1); d[p] *= dirt; d[p + 1] *= dirt; d[p + 2] *= dirt;
      } }
    pg.setTransform(1, 0, 0, 1, 0, 0); pg.putImageData(img, 0, 0); }
  g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(pc, 0, 0); g.restore();
  // roughness and height masks of the surviving paint
  { const pm = mk(size, size), pmg = pm.getContext('2d'); pmg.drawImage(pc, 0, 0);
    pmg.globalCompositeOperation = 'source-in'; pmg.fillStyle = RC(0.62, 0.22); pmg.fillRect(0, 0, size, size);
    gr.save(); gr.setTransform(1, 0, 0, 1, 0, 0); gr.drawImage(pm, 0, 0, rs, rs); gr.restore();
    if (gh) { pmg.globalCompositeOperation = 'source-over'; pmg.clearRect(0, 0, size, size); pmg.drawImage(pc, 0, 0); pmg.globalCompositeOperation = 'source-in'; pmg.fillStyle = MASK.paint; pmg.fillRect(0, 0, size, size);
      gh.save(); gh.setTransform(1, 0, 0, 1, 0, 0); gh.drawImage(pm, 0, 0, hs, hs); gh.restore(); } }
  // puddles: low spots in the ruts hold water (wet roads only)
  const PF = 128, pud = waveField(PF, seed + 31, 26, 5, 1.1), puddle = new Float32Array(PF * PF);
  if (wet) {
    const rut = (u) => { let m = 0; for (const c of bandX) m = Math.max(m, Math.exp(-(((u - c) / 0.04) ** 2))); for (const c of centreX) m = Math.max(m, Math.exp(-(((u - c) / 0.022) ** 2))); return m; };
    const pcv = mk(PF, PF), pcg = pcv.getContext('2d'), pi = pcg.createImageData(PF, PF);
    for (let y = 0; y < PF; y++) for (let x = 0; x < PF; x++) {
      const v = pud[y * PF + x] + rut((x + 0.5) / PF) * 0.2, t = clamp((v - 0.6) / 0.1, 0, 1), s = t * t * (3 - 2 * t);
      puddle[y * PF + x] = s; const q = (y * PF + x) * 4; pi.data[q + 3] = s * 80;
    }
    pcg.putImageData(pi, 0, 0);
    g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.imageSmoothingQuality = 'high'; g.drawImage(pcv, 0, 0, size, size); g.restore();
  }
  // paint wear specks on top of everything
  g.fillStyle = 'rgba(70,70,72,0.5)';
  for (let i = 0; i < 4000; i++) { const which = r(), u = which < 0.33 ? 0.42 / 11 : which < 0.66 ? 1 - 0.42 / 11 : 0.5; g.globalAlpha = 0.25 + r() * 0.5; g.fillRect(u * W + (r() - 0.5) * 0.2 * mW, r() * W, 1 + r() * 2.5, 1 + r() * 5); }
  g.globalAlpha = 1;

  // ---- roughness: noise, edges and puddles in the wet channel
  { const img = gr.getImageData(0, 0, rs, rs), d = img.data, rr = mulberry32(seed + 9);
    for (let y = 0; y < rs; y++) for (let x = 0; x < rs; x++) {
      const p = (y * rs + x) * 4, u = x / rs, n = (rr() - 0.5) * 22;
      let wv = d[p + 1];
      if (wet) { const sx = (x / rs) * PF, sy = (y / rs) * PF, xx = sx | 0, yy = sy | 0, fx = sx - xx, fy = sy - yy;
        const a = puddle[(yy % PF) * PF + (xx % PF)], b = puddle[(yy % PF) * PF + ((xx + 1) % PF)], c2 = puddle[((yy + 1) % PF) * PF + (xx % PF)], d2 = puddle[((yy + 1) % PF) * PF + ((xx + 1) % PF)];
        const pu = (a * (1 - fx) + b * fx) * (1 - fy) + (c2 * (1 - fx) + d2 * fx) * fy; wv = wv + (0.035 * 255 - wv) * pu + n * 0.4; }
      else wv = d[p] * 0.9;
      d[p] = clamp(d[p] + n, 0, 255); d[p + 1] = clamp(wv, 0, 255); d[p + 2] = 0; d[p + 3] = 255; void u;
    }
    gr.setTransform(1, 0, 0, 1, 0, 0); gr.putImageData(img, 0, 0); }

  const out = { map: tex(col, { aniso: 16 }), rough: tex(rc, { linear: true, aniso: 8 }), normal: null };
  // ---- height field -> normal map (High and Ultra)
  if (hi) {
    const m = gh.getImageData(0, 0, hs, hs).data, hf = new Float32Array(hs * hs), rr = mulberry32(seed + 13), k = hs / W;
    for (let i = 0; i < hf.length; i++) hf[i] = 0.5 + (rr() - 0.5) * 0.35;
    for (const [x, y, rad, v] of stones) { const R = Math.max(1, Math.ceil(rad * k * 1.6)), cx = x * k, cy = y * k, h = v < 0.5 ? 0.28 : 0.12;
      for (let dy = -R; dy <= R; dy++) for (let dx = -R; dx <= R; dx++) { const q = ((Math.floor(cy) + dy + hs) % hs) * hs + ((Math.floor(cx) + dx + hs) % hs), d2 = (dx * dx + dy * dy) / (R * R); if (d2 < 1) hf[q] += h * (1 - d2); } }
    for (let i = 0; i < hf.length; i++) {
      const q = i * 4, crack = m[q] / 255, paint = m[q + 1] / 255, rut = m[q + 2] / 255;
      let pu = 0;
      if (wet) { const sx = ((i % hs) / hs) * PF, sy = (((i / hs) | 0) / hs) * PF, xx = sx | 0, yy = sy | 0, fx = sx - xx, fy = sy - yy;
        pu = (puddle[(yy % PF) * PF + (xx % PF)] * (1 - fx) + puddle[(yy % PF) * PF + ((xx + 1) % PF)] * fx) * (1 - fy) + (puddle[((yy + 1) % PF) * PF + (xx % PF)] * (1 - fx) + puddle[((yy + 1) % PF) * PF + ((xx + 1) % PF)] * fx) * fy; }
      let h = hf[i]; h = h + (0.5 - h) * Math.max(rut * 0.7, pu * 0.92);        // polished flat in the wheel paths, and under standing water
      h = h + (0.52 - h) * paint * 0.75;                   // paint fills the texture
      hf[i] = h - crack * 0.5;
    }
    out.normal = tex(normalFromHeight(boxBlurWrap(hf, hs, hs), hs, hs, 7), { linear: true, aniso: 8 });
  }
  return out;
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


// ---------------------------------------------------------------- vehicle materials
// Pebbled leather: tileable cellular height (R) with a little roughness variation (G). Sampled triplanar in the rider shader.
export function leatherPebble(size = 128) {
  const r = mulberry32(2207), N = 14, pts = [];
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) pts.push([(i + 0.15 + r() * 0.7) / N, (j + 0.15 + r() * 0.7) / N]);
  const c = mk(size, size), g = c.getContext('2d'), img = g.createImageData(size, size), d = img.data;
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const px = x / size, py = y / size, gi = Math.floor(px * N), gj = Math.floor(py * N);
    let f1 = 9, f2 = 9;
    for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
      const ci = (gi + di + N) % N, cj = (gj + dj + N) % N, p = pts[cj * N + ci];
      const ux = ((gi + di) + (p[0] * N - ci)) / N - px, uy = ((gj + dj) + (p[1] * N - cj)) / N - py, dd = Math.hypot(ux, uy) * N;
      if (dd < f1) { f2 = f1; f1 = dd; } else if (dd < f2) f2 = dd;
    }
    const crease = clamp((f2 - f1) / 0.42, 0, 1), dome = clamp(1 - f1 / 0.9, 0, 1);
    const h = Math.pow(crease, 0.8) * 0.75 + dome * 0.25, i = (y * size + x) * 4;
    d[i] = h * 255; d[i + 1] = (0.35 + 0.65 * crease) * 255; d[i + 2] = 128; d[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  return tex(c, { linear: true, aniso: 4 });
}

// Wood grain for the bat: u runs round the handle, v along it, so the streaks follow the length.
export function woodGrain() {
  const W = 256, H = 256, c = mk(W, H), g = c.getContext('2d'), r = mulberry32(88);
  g.fillStyle = '#b98a52'; g.fillRect(0, 0, W, H);
  for (let x = 0; x < W; x++) {
    const ring = 0.5 + 0.5 * Math.sin(x / W * 6.283 * 7 + Math.sin(x * 0.21) * 1.4), l = 38 + ring * 22 + (r() - 0.5) * 14;
    g.fillStyle = `hsla(${28 + ring * 6},${48 + r() * 12}%,${l}%,${0.55})`; g.fillRect(x, 0, 1, H);
  }
  for (let i = 0; i < 420; i++) {            // pores and fine long fibres
    const x = r() * W, y = r() * H, l = 6 + r() * 40;
    g.strokeStyle = `rgba(${r() < 0.6 ? '50,28,10' : '230,190,130'},${0.1 + r() * 0.16})`; g.lineWidth = 0.6 + r() * 0.8;
    g.beginPath(); g.moveTo(x, y); g.lineTo(x + (r() - 0.5) * 2, y + l); g.stroke();
  }
  for (let k = 0; k < 3; k++) {              // a few knots
    const x = r() * W, y = r() * H, rr = 4 + r() * 6;
    const gr = g.createRadialGradient(x, y, 0, x, y, rr * 2.4); gr.addColorStop(0, 'rgba(40,20,8,0.75)'); gr.addColorStop(0.5, 'rgba(70,38,16,0.35)'); gr.addColorStop(1, 'rgba(70,38,16,0)');
    g.fillStyle = gr; g.fillRect(x - rr * 3, y - rr * 3, rr * 6, rr * 6);
  }
  for (let i = 0; i < 26; i++) {             // dents and scuffs from use
    const x = r() * W, y = r() * H;
    g.strokeStyle = `rgba(30,18,10,${0.2 + r() * 0.3})`; g.lineWidth = 1; g.beginPath(); g.moveTo(x, y); g.lineTo(x + (r() - 0.5) * 22, y + (r() - 0.5) * 8); g.stroke();
  }
  return tex(c, { aniso: 4 });
}

// Brushed, scratched steel. Layout for blades: u across the width (spine at 0, polished edge bevel at 1, a wavy temper
// line near 0.76), v along the length with the streaks running that way. Chain links get (v, u) so the grain follows the wire.
export function brushedSteel() {
  const W = 128, H = 256, c = mk(W, H), g = c.getContext('2d'), r = mulberry32(131);
  g.fillStyle = '#9a9ea6'; g.fillRect(0, 0, W, H);
  for (let x = 0; x < W; x++) { const l = 50 + (r() - 0.5) * 26 + Math.sin(x * 0.7) * 3; g.fillStyle = `hsla(215,6%,${l}%,0.7)`; g.fillRect(x, 0, 1, H); }
  for (let i = 0; i < 700; i++) {            // fine brushing
    const x = r() * W, y = r() * H, l = 20 + r() * 110;
    g.strokeStyle = `rgba(${r() < 0.5 ? '255,255,255' : '40,44,52'},${0.05 + r() * 0.1})`; g.lineWidth = 0.5 + r() * 0.7;
    g.beginPath(); g.moveTo(x, y); g.lineTo(x + (r() - 0.5) * 0.8, y + l); g.stroke();
  }
  // darker spine with a ridge, temper line, polished edge
  const sp = g.createLinearGradient(0, 0, W * 0.16, 0); sp.addColorStop(0, 'rgba(20,22,26,0.55)'); sp.addColorStop(1, 'rgba(20,22,26,0)'); g.fillStyle = sp; g.fillRect(0, 0, W * 0.16, H);
  g.strokeStyle = 'rgba(235,240,250,0.55)'; g.lineWidth = 2.2; g.beginPath();
  for (let y = 0; y <= H; y += 4) { const x = W * 0.76 + Math.sin(y * 0.19) * 3.2 + Math.sin(y * 0.071 + 1) * 4; if (y) g.lineTo(x, y); else g.moveTo(x, y); } g.stroke();
  const ed = g.createLinearGradient(W * 0.86, 0, W, 0); ed.addColorStop(0, 'rgba(255,255,255,0)'); ed.addColorStop(0.55, 'rgba(250,252,255,0.65)'); ed.addColorStop(1, 'rgba(255,255,255,0.9)');
  g.fillStyle = ed; g.fillRect(W * 0.86, 0, W * 0.14, H);
  for (let i = 0; i < 60; i++) {             // deep scratches at odd angles, and a few nicks along the edge
    const x = r() * W, y = r() * H, a = r() * 1.4 - 0.7, l = 8 + r() * 36;
    g.strokeStyle = r() < 0.55 ? 'rgba(255,255,255,0.28)' : 'rgba(20,22,28,0.3)'; g.lineWidth = 0.6 + r() * 0.5;
    g.beginPath(); g.moveTo(x, y); g.lineTo(x + Math.sin(a) * l, y + Math.cos(a) * l); g.stroke();
  }
  for (let i = 0; i < 6; i++) { const y = r() * H; g.fillStyle = 'rgba(30,32,36,0.8)'; g.fillRect(W - 3 - r() * 3, y, 6, 1 + r() * 3); }
  return tex(c, { aniso: 4 });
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
