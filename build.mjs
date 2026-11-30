// Bundles src/ into one self-contained index.html: game code, three.js and
// the two UI typefaces are all inlined, so it runs with no server or network.
import { build } from 'esbuild';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';

const dev = process.argv.includes('--dev');
const out = await build({
  entryPoints: ['src/main.js'], bundle: true, format: 'iife', minify: !dev, write: false,
  target: ['es2020'], legalComments: 'none', logLevel: 'warning',
});
const js = out.outputFiles[0].text.replace(/<\/script/gi, '<\\/script');

const face = (family, pkg, weight) => {
  const b64 = readFileSync(`node_modules/@fontsource/${pkg}/files/${pkg}-latin-${weight}-normal.woff2`).toString('base64');
  return `@font-face{font-family:'${family}';font-style:normal;font-weight:${weight};font-display:swap;src:url(data:font/woff2;base64,${b64}) format('woff2')}`;
};
const fonts = [500, 600, 700].flatMap((w) => [face('Teko', 'teko', w), face('Rajdhani', 'rajdhani', w)]).join('\n');

const html = readFileSync('src/index.template.html', 'utf8')
  .replace('/*__FONTS__*/', () => fonts)
  .replace('/*__BUNDLE__*/', () => js);
writeFileSync('index.html', html);
console.log(`index.html  ${(html.length / 1024).toFixed(0)} KB`);
// GitHub Pages serves /docs, so keep a playable copy there (the release build only).
if (!dev) { mkdirSync('docs/play', { recursive: true }); writeFileSync('docs/play/index.html', html); }
