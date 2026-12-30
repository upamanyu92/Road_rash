// Renders the 1024x500 Google Play feature graphic from a gameplay screenshot and the game's own typeface.
// usage: tools/store-shots.sh /tmp/bg feature && node tools/make-feature.mjs [source=/tmp/bg/feature-bg.jpg] [out=store/graphics/feature-graphic-1024x500.png]
// Needs `npm install` for the typeface, and Playwright.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }
const [src = '/tmp/bg/feature-bg.jpg', out = 'store/graphics/feature-graphic-1024x500.png'] = process.argv.slice(2);
const b64 = (f) => readFileSync(f).toString('base64');
const teko = b64('node_modules/@fontsource/teko/files/teko-latin-700-normal.woff2');
const raj = b64('node_modules/@fontsource/rajdhani/files/rajdhani-latin-700-normal.woff2');
mkdirSync('store/graphics', { recursive: true });
const html = `<html><body style="margin:0"><style>
@font-face{font-family:T;font-weight:700;src:url(data:font/woff2;base64,${teko}) format('woff2')}
@font-face{font-family:R;font-weight:700;src:url(data:font/woff2;base64,${raj}) format('woff2')}
.f{position:relative;width:1024px;height:500px;overflow:hidden;background:#000;color:#fff}
.f .bg{position:absolute;inset:0;background:url(data:image/jpeg;base64,${b64(src)}) 0% 50%/cover no-repeat}
.f .sh{position:absolute;inset:0;background:linear-gradient(90deg,rgba(6,6,9,.96) 0%,rgba(6,6,9,.82) 34%,rgba(6,6,9,.0) 66%),linear-gradient(0deg,rgba(6,6,9,.55),rgba(6,6,9,0) 40%)}
.t{position:absolute;left:56px;top:96px}
.t h1{margin:0;font:700 118px/.86 T;letter-spacing:3px;text-transform:uppercase;text-shadow:0 4px 24px #000a}
.t h1 em{font-style:normal;color:#ff3b1f}
.t p{margin:20px 0 0;font:700 30px/1 R;letter-spacing:7px;color:#ffb020;text-transform:uppercase}
.t small{display:block;margin-top:16px;font:700 20px/1 R;letter-spacing:3px;color:#e8e8ee;text-transform:uppercase}
</style><div class="f"><div class="bg"></div><div class="sh"></div>
<div class="t"><h1>Redline<br><em>Riot</em></h1><p>Race. Fight. Survive.</p><small>24 levels · weapons · 2–4 player Bluetooth</small></div></div></body></html>`;
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: 1024, height: 500 }, deviceScaleFactor: 1 });
await page.setContent(html); await page.waitForTimeout(500);
writeFileSync(out, await page.screenshot());
await browser.close(); console.log(out);
