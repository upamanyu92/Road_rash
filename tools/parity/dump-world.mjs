// Reference values from the original game (levels, random numbers, noise, road and terrain) for game/tests/parity_world.gd.
//   node tools/parity/dump-world.mjs game/tests/ref/world.json
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { TRACKS, RIVALS, rivalWeapon, perksFor } from '../../src/config.js';
import { mulberry32, Noise } from '../../src/util.js';
import { Track } from '../../src/track.js';
const r = mulberry32(12345), n = new Noise(77), out = { tracks: TRACKS };
out.rng = Array.from({ length: 50 }, () => r());
out.noise = Array.from({ length: 40 }, (_, i) => [n.n2(i * 0.37 - 5, i * 1.13 + 0.2), n.fbm(i * 0.71, -i * 0.29, 4)]);
out.weapons = TRACKS.map((d) => RIVALS.map((_, i) => rivalWeapon(d, i)));
out.perks = [0, 5, 13, 24].map(perksFor);
out.road = [0, 1, 2, 3, 4, 9, 17, 23].map((k) => {
  const t = new Track(TRACKS[k]), o = {}, pts = [], ter = [], q = mulberry32(k + 5);
  for (let i = 0; i < 60; i++) { t.sample(i * t.length / 60 + 1.7, o); pts.push([o.x, o.y, o.z, o.tx, o.ty, o.tz, o.rx, o.ry, o.rz, o.ux, o.uy, o.uz, o.curv]); }
  for (let i = 0; i < 60; i++) { const s = q() * t.length, x = (q() - 0.5) * (i < 30 ? 50 : 600); t.sample(s, o); const X = o.x + o.rx * x, Z = o.z + o.rz * x; ter.push([X, Z, t.heightAt(X, Z), t.roadDist(X, Z)]); }
  return { k, n: t.n, length: t.length, gw: t.gw, gh: t.gh, pts, ter };
});
mkdirSync(dirname(process.argv[2]), { recursive: true }); writeFileSync(process.argv[2], JSON.stringify(out)); console.log('wrote', process.argv[2]);
