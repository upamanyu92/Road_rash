// Cruise slower than the pack so rivals and police engage; record what they do to us.
const dt = 1 / 60, log = [];
const msg = g.hud.message.bind(g.hud); g.hud.message = (t, k) => { log.push(`${g.raceT.toFixed(1)}s ${t}`); msg(t, k); };
g.startRace();
let hits = 0, lastHp = 100, minHp = 100, t = 0;
while (t < 150 && g.phase !== 'results') {
  const p = g.player; let tx = 0.4;
  for (const c of g.traffic.cars) { if (!c.active) continue; const ds = c.s - p.s, rel = p.v - c.v; if (ds > -3 && ds < 20 + rel * 2.2 && Math.abs(c.x - tx) < c.halfW + 1.5) tx = c.dir > 0 ? c.x - c.halfW - 1.7 : c.x + c.halfW + 1.9; }
  g.input.keys.ArrowUp = p.v < 46; g.input.keys.ArrowLeft = p.x > tx + 0.35; g.input.keys.ArrowRight = p.x < tx - 0.35;
  g.step(dt); t += dt;
  if (p.health < lastHp - 0.5) hits++; lastHp = p.health; minHp = Math.min(minHp, p.health);
}
return { t: +t.toFixed(1), phase: g.phase, kind: g.endKind, hitsTaken: hits, minHp: Math.round(minHp), crashes: g.player.crashes, dmg: Math.round(g.player.dmg), rank: g.rank(), title: document.getElementById('resTitle').textContent, log: log.slice(0, 40) };
