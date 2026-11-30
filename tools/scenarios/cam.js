// Race for a few seconds, optionally switch to the rider's-eye camera, and leave a frame for a screenshot.
const dt = 1 / 60, a = window.__a || {};
g.startRace();
if (a.w) g.player.setWeapon(a.w);
if (a.fp) g.camMode = 1;
for (let i = 0; i < (a.secs || 9) * 60; i++) {
  const p = g.player; let tx = 0.4;
  for (const c of g.traffic.cars) { if (!c.active) continue; const ds = c.s - p.s, rel = p.v - c.v; if (ds > -3 && ds < 20 + rel * 2.2 && Math.abs(c.x - tx) < c.halfW + 1.5) tx = c.dir > 0 ? c.x - c.halfW - 1.7 : c.x + c.halfW + 1.9; }
  g.input.keys.ArrowUp = true; g.input.keys.ArrowLeft = p.x > tx + 0.35; g.input.keys.ArrowRight = p.x < tx - 0.35;
  if (a.swingAt && i === a.swingAt) p.attack('punch', 1);
  g.step(dt);
}
document.getElementById('count').style.display = 'none';
g.phase = 'boot'; g.post.render(g.scene, g.camera);
return { kmh: g.player.v * 3.6 | 0, weapon: g.player.weapon };
