// Renders the launcher icon (a rev counter with the needle in the red) to the
// PNG sizes Android needs. Run once; the PNGs are committed under android/res.
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }

const pt = (cx, cy, r, deg) => [cx + r * Math.cos(deg * Math.PI / 180), cy + r * Math.sin(deg * Math.PI / 180)];
const arc = (cx, cy, r, a0, a1) => { const [x0, y0] = pt(cx, cy, r, a0), [x1, y1] = pt(cx, cy, r, a1); return `M${x0.toFixed(2)} ${y0.toFixed(2)}A${r} ${r} 0 ${a1 - a0 > 180 ? 1 : 0} 1 ${x1.toFixed(2)} ${y1.toFixed(2)}`; };
const CX = 216, CY = 244, R = 110;
const ticks = [150, 190, 230, 270, 310, 350, 390].map((a) => { const [x0, y0] = pt(CX, CY, R - 36, a), [x1, y1] = pt(CX, CY, R - 24, a); return `<line x1="${x0}" y1="${y0}" x2="${x1}" y2="${y1}" stroke="rgba(255,255,255,.55)" stroke-width="6" stroke-linecap="round"/>`; }).join('');
const [nx, ny] = pt(CX, CY, R - 16, 352);
const BG = `<defs><radialGradient id="g" cx="50%" cy="38%" r="75%"><stop offset="0" stop-color="#2a2a33"/><stop offset="1" stop-color="#050507"/></radialGradient>
  <linearGradient id="s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ff5a22" stop-opacity=".0"/><stop offset="1" stop-color="#ff3b1f" stop-opacity=".5"/></linearGradient></defs>
  <rect width="432" height="432" fill="url(#g)"/><path d="M0 432L432 250V432Z" fill="url(#s)"/>`;
const FG = `<path d="${arc(CX, CY, R, 150, 322)}" fill="none" stroke="#ffb020" stroke-width="28" stroke-linecap="round"/>
  <path d="${arc(CX, CY, R, 334, 390)}" fill="none" stroke="#ff3b1f" stroke-width="28" stroke-linecap="round"/>${ticks}
  <line x1="${CX}" y1="${CY}" x2="${nx}" y2="${ny}" stroke="#fff" stroke-width="15" stroke-linecap="round"/>
  <circle cx="${CX}" cy="${CY}" r="22" fill="#fff"/><circle cx="${CX}" cy="${CY}" r="9" fill="#16161a"/>`;
const svg = (inner, clip) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432" width="100%" height="100%">${clip ? '<clipPath id="c"><rect width="432" height="432" rx="92"/></clipPath><g clip-path="url(#c)">' : ''}${inner}${clip ? '</g>' : ''}</svg>`;

const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] });
const shot = async (markup, size, file) => {
  const page = await browser.newPage({ viewport: { width: size, height: size }, deviceScaleFactor: 1 });
  await page.setContent(`<html><body style="margin:0;background:transparent">${markup}</body></html>`);
  writeFileSync(file, await page.screenshot({ omitBackground: true }));
  await page.close();
};
const res = 'android/res';
mkdirSync(`${res}/mipmap-xxxhdpi`, { recursive: true });
await shot(svg(BG), 432, `${res}/mipmap-xxxhdpi/ic_launcher_bg.png`);
await shot(svg(FG), 432, `${res}/mipmap-xxxhdpi/ic_launcher_fg.png`);
// legacy icon for Android 7: both layers, zoomed to the adaptive-icon safe area, rounded corners
const legacy = svg(`${BG}<g transform="translate(216 216) scale(1.28) translate(-216 -236)">${FG}</g>`, true);
for (const [dpi, px] of [['mdpi', 48], ['hdpi', 72], ['xhdpi', 96], ['xxhdpi', 144], ['xxxhdpi', 192]]) {
  mkdirSync(`${res}/mipmap-${dpi}`, { recursive: true });
  await shot(legacy, px, `${res}/mipmap-${dpi}/ic_launcher.png`);
}
await shot(`<div style="display:flex;gap:24px;padding:24px;background:#888"><div style="width:216px;height:216px;border-radius:50%;overflow:hidden;position:relative">${svg(BG)}<div style="position:absolute;inset:0">${svg(FG)}</div></div><div style="width:192px;height:192px">${legacy}</div></div>`, 520, '/home/claude/shots/icon_preview.png').catch(() => {});
// Play Console store icon: 512x512, opaque, full square (Play rounds it itself)
mkdirSync('store/graphics', { recursive: true });
await shot(svg(`${BG}<g transform="translate(216 216) scale(1.12) translate(-216 -236)">${FG}</g>`), 512, 'store/graphics/icon-512.png');
await browser.close();
console.log('icons written');
