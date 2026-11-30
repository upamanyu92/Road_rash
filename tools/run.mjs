// Loads the built game headlessly and runs a scenario script against it.
// usage: node tools/run.mjs scenario.js [track] [q] [w] [h] [shot.png]
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }
const [file, track = '0', q = 'low', w = '640', h = '360', shot = ''] = process.argv.slice(2);
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox'] });
const ctx = await browser.newContext({ viewport: { width: +w, height: +h }, deviceScaleFactor: 1, hasTouch: process.env.TOUCH === '1', isMobile: process.env.TOUCH === '1' });
const page = await ctx.newPage();
const errs = [];
page.on('console', (m) => { if (m.type() === 'error') errs.push('error: ' + m.text().slice(0, 300)); });
page.on('pageerror', (e) => errs.push('PAGEERROR: ' + (e.stack || e.message).slice(0, 900)));
if (process.env.FRESH !== '1') await page.addInitScript((t) => { try { localStorage.setItem('redline-riot-v1', JSON.stringify({ cash: 0, bikes: [true, true, true, true, true], bike: 0, track: t, cleared: 24, weapons: { chain: true, bat: true, machete: true, katana: true }, weapon: window.__w || null, best: {}, quality: 'auto', muted: true, music: false })); } catch (e) {} }, +track);
await page.goto('file://' + process.cwd() + '/index.html?q=' + q);
await page.waitForFunction(() => window.__rr && window.__rr.phase === 'menu', null, { timeout: 120000 });
if (process.env.SECS) await page.evaluate((v) => { window.__secs = v; }, +process.env.SECS);
if (process.env.A) await page.evaluate((v) => { window.__a = JSON.parse(v); }, process.env.A);
const body = readFileSync(file, 'utf8');
const res = await page.evaluate(`(async () => { const g = window.__rr; ${body} })()`);
if (shot) { await page.waitForTimeout(700); await page.screenshot({ path: shot }); }
console.log(typeof res === 'string' ? res : JSON.stringify(res, null, 1));
if (errs.length) console.log('ERRORS:\n' + [...new Set(errs)].slice(0, 20).join('\n'));
await browser.close();
