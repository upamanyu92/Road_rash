// Renders the Google Play screenshots from the built game (index.html) in headless Chrome.
// usage: node tools/store-shots.mjs [outDir=store/screenshots]
// Phone: 1920x1080 (landscape, touch controls). 7" tablet: 1920x1200. 10" tablet: 2560x1600.
import { createRequire } from 'node:module';
import { mkdirSync } from 'node:fs';
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }
const out = process.argv[2] || 'store/screenshots';
mkdirSync(out, { recursive: true });

// Each scene runs inside the page with `g` (the game) and `a` (its arguments).
const DRIVE = `
const dt = 1 / 60;
const drive = (secs, hook) => { for (let i = 0; i < secs * 60; i++) { const p = g.player; let tx = 0.4;
  for (const c of g.traffic.cars) { if (!c.active) continue; const ds = c.s - p.s, rel = p.v - c.v; if (ds > -3 && ds < 20 + rel * 2.2 && Math.abs(c.x - tx) < c.halfW + 1.5) tx = c.dir > 0 ? c.x - c.halfW - 1.7 : c.x + c.halfW + 1.9; }
  g.input.keys.ArrowUp = true; g.input.keys.ArrowLeft = p.x > tx + 0.35; g.input.keys.ArrowRight = p.x < tx - 0.35; if (hook) hook(i); g.step(dt); } };
const freeze = () => { const c = document.getElementById('count'); if (c) c.style.display = 'none'; g.fade = 1; g.phase = 'boot'; g.post.render(g.scene, g.camera); };
`;
const race = `${DRIVE}
g.sel.track = a.track; await new Promise((r) => g.load(a.track, r)); g.startRace(); if (a.w) g.player.setWeapon(a.w); if (a.fp) g.camMode = 1;
drive(a.secs || 10, (i) => { if (a.swing && i === a.swing) { const r = g.rivals[0]; r.state = 'ride'; r.s = g.player.s + 1; r.x = g.player.x + 1.5; r.v = g.player.v; g.player.attack('punch', 1); } });
if (a.clean) for (const id of ['hud', 'touch']) document.getElementById(id).style.display = 'none';
freeze(); return 'ok';`;
const garage = `g.save.cleared = 9; g.save.cash = 14250; g.save.weapons = { chain: true, bat: true }; g.save.weapon = 'bat'; g.save.bikes = [true, true, true, false, false];
g.save.best = { coast: 1, desert: 2, forest: 1, city: 3 }; g.sel.weapon = 'machete'; g.sel.bike = 2; g.toMenu(); for (let i = 0; i < 120; i++) g.step(1 / 60); return 'ok';`;
const lobby = `const ev = ['state|-1|hosting'];
window.RRNative = { btHost() {}, btScan() {}, btConnect() {}, btSend() {}, btClose() {}, btPoll() { return ev.splice(0).join('\\n'); } };
g.hud.mpKind = 'bt'; g.save.name = 'UPAMANYU'; g.hud.lobbyOpen(); g.hud.lobbyAct('main');
ev.push('open|1|Pixel 8', 'msg|1|["hi","ROHAN",1]', 'open|2|Galaxy S23', 'msg|2|["hi","MEERA",2]'); for (let i = 0; i < 30; i++) g.step(1 / 60); return 'ok';`;
const results = `${DRIVE}
g.sel.track = a.track; await new Promise((r) => g.load(a.track, r)); g.startRace(); drive(5); g.player.s = g.track.finish - 150; g.stats.takedowns = 3; g.stats.near = 4;
for (let i = 0; i < 60 * 14 && g.phase !== 'results'; i++) { g.input.keys.ArrowUp = true; g.step(dt); }
g.phase = 'boot'; g.post.render(g.scene, g.camera); return g.phase;`;

const SCENES = [
  ['race-coast',   race,    { track: 0, secs: 11, w: 'katana', swing: 420 }],
  ['race-night',   race,    { track: 3, secs: 12 }],
  ['race-sunset',  race,    { track: 5, secs: 10, w: 'machete' }],
  ['race-storm',   race,    { track: 19, secs: 10, fp: true }],
  ['garage',       garage,  { scale: 1.34 }], // a larger CSS viewport so the whole garage fits
  ['multiplayer',  lobby,   {}],
  ['results',      results, { track: 1 }],
  ['bg-sunset',    race,    { track: 5, secs: 10, w: 'machete', clean: true }], // HUD-free frame for tools/make-feature.mjs (ONLY=bg-sunset)
];
const SIZES = {
  phone: [960, 540, 2, SCENES.map((s) => s[0]).filter((n) => !n.startsWith('bg-'))],
  tablet7: [960, 600, 2, ['race-coast', 'race-night', 'garage']],
  tablet10: [1280, 800, 2, ['race-sunset', 'race-storm', 'multiplayer']],
  bg: [1024, 500, 2, ['bg-sunset']],
};
const launch = () => chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox'] });
let browser = await launch();
const only = process.env.ONLY ? process.env.ONLY.split(',') : null;
for (const [kind, [w, h, dpr, names]] of Object.entries(SIZES)) {
  let n = 0;
  for (const [name, body, args] of SCENES) {
    if (kind === 'bg' && !only) continue;
    if (!names.includes(name) || (only && !only.includes(kind + '/' + name) && !only.includes(name))) continue;
    n++;
    for (let attempt = 1; attempt <= 3; attempt++) {
      try {
      const ctx = await browser.newContext({ viewport: { width: Math.round(w * (args.scale || 1)), height: Math.round(h * (args.scale || 1)) }, deviceScaleFactor: dpr / (args.scale || 1), hasTouch: true, isMobile: true });
      const page = await ctx.newPage();
      const errs = []; page.on('pageerror', (e) => errs.push(e.message.slice(0, 200)));
      await page.addInitScript(() => { try { localStorage.setItem('redline-riot-v1', JSON.stringify({ cash: 14250, bikes: [true, true, true, true, true], bike: 2, track: 0, cleared: 24, weapons: { chain: true, bat: true, machete: true, katana: true }, weapon: 'bat', best: {}, quality: 'high', muted: true, music: false, autoGas: false, name: 'UPAMANYU' })); } catch (e) {} });
      await page.goto('file://' + process.cwd() + '/index.html?q=high');
      await page.waitForFunction(() => window.__rr && window.__rr.phase === 'menu', null, { timeout: 180000 });
      await page.evaluate((v) => { window.__a = v; }, args);
      await page.evaluate(`(async () => { const g = window.__rr, a = window.__a; ${body} })()`);
      await page.waitForTimeout(900);
      const file = `${out}/${kind}-${n}-${name}.jpg`;
      await page.screenshot({ path: file, type: 'jpeg', quality: 92 });
      console.log(file, errs.length ? 'ERR ' + errs[0] : '');
      await ctx.close();
        break;
      } catch (e) { console.log('retry', name, e.message.split('\n')[0]); try { await browser.close(); } catch {} browser = await launch(); }
    }
  }
}
await browser.close();
