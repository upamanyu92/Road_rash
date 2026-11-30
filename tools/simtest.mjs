// Headless full-race simulation with a crude autopilot; reports the outcome and any runtime errors.
// usage: node tools/simtest.mjs [track=0] [bike=0] [maxSeconds=260] [q=low]
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }
const [track = '0', bike = '0', maxS = '260', q = 'low'] = process.argv.slice(2);
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: 640, height: 360 } });
const errs = [];
page.on('console', (m) => { if (m.type() === 'error') errs.push('error: ' + m.text().slice(0, 300)); });
page.on('pageerror', (e) => errs.push('PAGEERROR: ' + (e.stack || e.message).slice(0, 900)));
await page.addInitScript(([t, b]) => { try { localStorage.setItem('redline-riot-v1', JSON.stringify({ cash: 0, bikes: [true, true, true, true, true], bike: b, track: t, cleared: 24, weapons: { chain: true, bat: true, machete: true, katana: true }, weapon: null, best: {}, quality: 'low', muted: true, music: false })); } catch (e) {} }, [+track, +bike]);
await page.goto('file://' + process.cwd() + '/index.html?q=' + q);
await page.waitForFunction(() => window.__rr && window.__rr.phase === 'menu', null, { timeout: 120000 });
const res = await page.evaluate((maxS) => {
  const g = window.__rr, log = [], dt = 1 / 60;
  const msg = g.hud.message.bind(g.hud); g.hud.message = (t, k) => { log.push(`${g.raceT.toFixed(1)}s ${t}`); msg(t, k); };
  g.startRace();
  let t = 0, minFt = 0, maxV = 0, nan = false;
  const t0 = performance.now();
  while (t < maxS && g.phase !== 'results') {
    const p = g.player; let tx = 0.4;
    for (const c of g.traffic.cars) { if (!c.active) continue; const ds = c.s - p.s, rel = p.v - c.v; if (ds > -3 && ds < 20 + rel * 2.2) { if (Math.abs(c.x - tx) < c.halfW + 1.5) tx = c.dir > 0 ? c.x - c.halfW - 1.7 : c.x + c.halfW + 1.9; } }
    g.input.keys.ArrowUp = true; g.input.keys.ArrowLeft = p.x > tx + 0.35; g.input.keys.ArrowRight = p.x < tx - 0.35;
    if ((t * 60 | 0) % 25 === 0) g.input.queue.push((t * 60 | 0) % 50 === 0 ? 'punch' : 'kick');
    g.input.keys.ShiftLeft = p.nitro > 0.9;
    g.step(dt); t += dt; maxV = Math.max(maxV, p.v);
    if (!isFinite(p.s) || !isFinite(p.x) || !isFinite(g.camera.position.x)) { nan = true; break; }
  }
  const rows = [...document.querySelectorAll('#resRows tr')].map((r) => r.textContent);
  return { simSeconds: +t.toFixed(1), wallMs: Math.round(performance.now() - t0), phase: g.phase, kind: g.endKind, rank: g.rank(), raceT: +g.raceT.toFixed(1), maxKmh: Math.round(maxV * 3.6), nan,
    stats: g.stats, dmg: Math.round(g.player.dmg), crashes: g.player.crashes, title: document.getElementById('resTitle').textContent, rows, cash: g.save.cash,
    rivals: g.rivals.map((r) => `${r.name}:${Math.round(r.s)}${r.finished ? 'F' + r.finishPos : ''}/c${r.crashes}`).join(' '), log: log.slice(0, 60) };
}, +maxS);
console.log(JSON.stringify(res, null, 1));
if (errs.length) console.log('ERRORS:\n' + [...new Set(errs)].slice(0, 20).join('\n'));
await browser.close();
