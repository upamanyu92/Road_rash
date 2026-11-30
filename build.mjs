// Bundles src/ into one self-contained index.html (no server or CDN needed).
import { build } from 'esbuild';
import { readFileSync, writeFileSync } from 'node:fs';

const dev = process.argv.includes('--dev');
const out = await build({
  entryPoints: ['src/main.js'], bundle: true, format: 'iife', minify: !dev, write: false,
  target: ['es2020'], legalComments: 'none', logLevel: 'warning',
});
const js = out.outputFiles[0].text.replace(/<\/script/gi, '<\\/script');
const html = readFileSync('src/index.template.html', 'utf8').replace('/*__BUNDLE__*/', () => js);
writeFileSync('index.html', html);
console.log(`index.html  ${(html.length / 1024).toFixed(0)} KB`);
