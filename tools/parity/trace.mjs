// Runs whole races in the original game with seeded random numbers and scripted riding, and writes what every rider did.
// game/tests/parity_race.gd rides the same races in the Godot build and compares.
//   node tools/parity/trace.mjs <index.html of the web game> <outDir>
import { createRequire } from 'node:module';
import { writeFileSync, mkdirSync } from 'node:fs';
import { gzipSync } from 'node:zlib';
const require = createRequire(import.meta.url);
let chromium; try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }
const [html, out] = process.argv.slice(2); mkdirSync(out, { recursive: true });
export const CASES = [
  { id: 'coast-clean', track: 0, bike: 0, cleared: 0, weapon: null, seed: 11, style: 'clean' },
  { id: 'desert-fight', track: 1, bike: 1, cleared: 3, weapon: 'chain', seed: 22, style: 'fight' },
  { id: 'city-wild', track: 3, bike: 2, cleared: 8, weapon: 'bat', seed: 33, style: 'wild' },
  { id: 'storm-fight', track: 4, bike: 2, cleared: 12, weapon: 'machete', seed: 44, style: 'fight' },
  { id: 'forest-wild', track: 10, bike: 3, cleared: 14, weapon: null, seed: 55, style: 'wild' },
  { id: 'desert-late', track: 17, bike: 4, cleared: 20, weapon: 'katana', seed: 66, style: 'fight' },
  { id: 'city-final', track: 23, bike: 4, cleared: 24, weapon: 'katana', seed: 77, style: 'clean' },
  { id: 'coast-bust', track: 8, bike: 1, cleared: 9, weapon: 'chain', seed: 88, style: 'brake' },
];
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox'] });
for (const c of CASES) {
  const page = await browser.newPage({ viewport: { width: 320, height: 180 } });
  await page.addInitScript((c) => localStorage.setItem('redline-riot-v1', JSON.stringify({ cash: 5000, bikes: [true, true, true, true, true], bike: c.bike, track: c.track, cleared: Math.max(c.track, c.cleared), weapons: { chain: true, bat: true, machete: true, katana: true }, weapon: c.weapon, best: {}, quality: 'low', muted: true, music: false })), c);
  await page.goto('file://' + html + '?q=low');
  await page.waitForFunction(() => window.__rr && window.__rr.phase === 'menu', null, { timeout: 120000 });
  const res = await page.evaluate((c) => {
    const g = window.__rr, nop = () => {};
    const M = (a) => () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
    g.loop = nop; for (const k of Object.getOwnPropertyNames(Object.getPrototypeOf(g.fx))) if (k !== 'constructor') g.fx[k] = nop;
    for (const k of Object.getOwnPropertyNames(Object.getPrototypeOf(g.audio))) if (k !== 'constructor') g.audio[k] = nop;
    g.emit = nop; g.onSlide = nop; g.hud.update = nop; g.hud.results = nop;
    g.onScrape = (b, side, dt) => { if (b.isPlayer) b.dmg = Math.min(100, b.dmg + dt * 5); };
    // the same roadside obstacles on both sides (the port seeds its own scenery)
    const or = M(c.seed + 1); g.world.obst = [];
    if (!g.def.city) for (let s = 300; s < g.track.finish; s += 26) { const x = (or() < 0.5 ? -1 : 1) * (8 + or() * 9), r = 0.25 + or() * 0.6; if ((x < 0 && g.world.walls.L !== null)) continue; g.world.addObstacle(s, x, r); }
    const log = []; g.hud.message = (t) => log.push([+g.raceT.toFixed(3), t]);
    const dr = M(c.seed + 2), inp = { steer: 0, throttle: 0, brake: 0, nitro: false, q: [], take() { const q = this.q; this.q = []; return q; } };
    g.input = inp; Math.random = M(c.seed);
    g.startRace(); g.player.setWeapon(c.weapon);
    const damp = (a, b, l, dt) => a + (b - a) * (1 - Math.exp(-l * dt)), rows = [];
    const W = [null, 'chain', 'bat', 'machete', 'katana', 'baton'], S = ['ride', 'crash', 'down', 'run', 'mount', 'dead'], PH = ['menu', 'countdown', 'race', 'ending', 'results'];
    let f = 0;
    const snap = () => rows.push([f, g.raceT, PH.indexOf(g.phase), g.raceCash, g.bikers[0].dmg, g.bikers[0].nitro, g.bikers[0].draft, g.cops.filter((x) => !x.out).length,
      ...g.bikers.flatMap((b) => [b.s, b.x, b.v, b.y, b.lean, b.health, S.indexOf(b.state), W.indexOf(b.weapon), b.rs, b.ry])]);
    for (; f < 60 * 260 && g.phase !== 'results'; f++) {
      const p = g.player, u = dr(), rdt = u < 0.02 ? 0.05 : u < 0.12 ? 1 / 30 : u < 0.3 ? 1 / 45 : 1 / 60, sec = f / 60;
      let tx = 0.4; for (const k of g.traffic.cars) { if (!k.active) continue; const ds = k.s - p.s, rel = p.v - k.v; if (ds > -3 && ds < 20 + rel * 2.2 && Math.abs(k.x - tx) < k.halfW + 1.5) tx = k.dir > 0 ? k.x - k.halfW - 1.7 : k.x + k.halfW + 1.9; }
      if (c.style === 'wild' && sec % 14 > 11) tx = (sec | 0) % 28 > 14 ? 12 : -12;      // off the road, into whatever is there
      const st = (p.x < tx - 0.35 ? 1 : 0) - (p.x > tx + 0.35 ? 1 : 0);
      inp.steer = damp(inp.steer, st, st === 0 ? 9 : 6.5, rdt);
      inp.brake = c.style === 'brake' && p.s > g.track.finish * 0.24 ? 1 : c.style === 'wild' && sec % 9 > 8.4 ? 1 : 0;
      inp.throttle = inp.brake ? 0 : 1; inp.nitro = p.nitro > 0.9 || (inp.nitro && p.nitro > 0.3);
      if (c.style !== 'clean' && f % 25 === 0) inp.q.push(f % 75 === 0 ? 'kick' : 'punch');
      let dt = rdt; if (g.slowmo > 0) { g.slowmo -= rdt; dt *= 0.32; } if (g.hitStop > 0) { g.hitStop -= rdt; dt *= 0.06; }
      g.time += dt; g.sim(dt);
      if (g.phase === 'ending') { g.endT -= rdt; if (g.endT <= 0) g.showResults(); }
      if (f % 20 === 0) snap();
    }
    snap();
    return { c, rows, log, frames: f, end: { kind: g.endKind, rank: g.rank(), cash: g.save.cash, stats: g.stats, splits: g.splits, cleared: g.save.cleared, finish: g.standings().map((b) => [b.name, b.finished ? b.finishT : 0]) } };
  }, c);
  writeFileSync(`${out}/${c.id}.json.gz`, gzipSync(JSON.stringify(res), { level: 9 }));
  console.log(c.id, res.frames, 'frames', res.end.kind, 'rank', res.end.rank, 'cash', res.end.cash, JSON.stringify(res.end.stats), res.log.length, 'messages');
  await page.close();
}
await browser.close();
