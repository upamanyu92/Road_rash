// Headless smoke test: loads the built game, optionally starts a race,
// fast-forwards the simulation and saves a screenshot.
// usage: node tools/shot.mjs out.png [q=high] [track=0] [mode=menu|race] [seconds=6] [w=1280] [h=720] [js=...]
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }
const [out, q = 'high', track = '0', mode = 'menu', secs = '6', w = '1280', h = '720', js = ''] = process.argv.slice(2);
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox', '--autoplay-policy=no-user-gesture-required'] });
const page = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 1 });
const errs = [];
page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') errs.push(m.type() + ': ' + m.text().slice(0, 400)); });
page.on('pageerror', (e) => errs.push('PAGEERROR: ' + (e.stack || e.message).slice(0, 900)));
await page.addInitScript((t) => { try { localStorage.setItem('redline-riot-v1', JSON.stringify({ cash: 0, bikes: [true, true, true], bike: 0, track: t, best: {}, quality: 'auto', muted: true, music: false })); } catch (e) {} }, +track);
const t0 = Date.now();
await page.goto('file://' + process.cwd() + '/index.html?q=' + q);
await page.waitForFunction(() => window.__rr && window.__rr.phase === 'menu', null, { timeout: 120000 }).catch((e) => errs.push('TIMEOUT waiting for menu'));
const tLoad = Date.now() - t0;
const info = await page.evaluate(async ({ mode, secs, js }) => {
  const g = window.__rr; if (!g || !g.scene) return { err: 'no game' };
  if (mode === 'race') {
    g.startRace();
    const dt = 1 / 60, n = Math.round(secs / dt);
    // simple autopilot: full throttle, steer back toward lane centre
    for (let i = 0; i < n; i++) {
      const p = g.player; g.input.keys.ArrowUp = true;
      g.input.keys.ArrowLeft = p.x > 2.2; g.input.keys.ArrowRight = p.x < 1.4;
      if (js) (0, eval)(js);
      g.step(dt);
    }
  } else { for (let i = 0; i < 30; i++) g.step(1 / 60); }
  const phase0 = g.phase; g.phase = 'boot';
  if (js && mode !== 'race') (0, eval)(js);
  const ri = g.renderer.info;
  g.post.render(g.scene, g.camera);
  return { phase: phase0, s: g.player.s | 0, v: (g.player.v * 3.6) | 0, x: +g.player.x.toFixed(2), state: g.player.state, rank: g.rank(), calls: ri.render.calls, tris: ri.render.triangles, geos: ri.memory.geometries, tex: ri.memory.textures, progs: ri.programs.length };
}, { mode, secs: +secs, js });
await page.waitForTimeout(800);
await page.screenshot({ path: out });
if (process.env.DUMP) {
  const { writeFileSync } = await import('node:fs');
  const data = await page.evaluate((k) => { const g = window.__rr; const m = g.world.mat[k]; return (m.map || m).image.toDataURL('image/png'); }, process.env.DUMP);
  writeFileSync(out.replace('.png', '_' + process.env.DUMP + '.png'), Buffer.from(data.split(',')[1], 'base64'));
}
console.log(JSON.stringify({ loadMs: tLoad, ...info }));
if (errs.length) console.log('ERRORS:\n' + [...new Set(errs)].slice(0, 25).join('\n'));
await browser.close();
