// Fast-forward a race for a few seconds and leave the frame on screen for a screenshot.
const dt = 1 / 60, secs = window.__secs || 10;
g.startRace();
for (let i = 0; i < secs * 60; i++) {
  const p = g.player; let tx = 0.4;
  for (const c of g.traffic.cars) { if (!c.active) continue; const ds = c.s - p.s, rel = p.v - c.v; if (ds > -3 && ds < 20 + rel * 2.2 && Math.abs(c.x - tx) < c.halfW + 1.5) tx = c.dir > 0 ? c.x - c.halfW - 1.7 : c.x + c.halfW + 1.9; }
  g.input.keys.ArrowUp = true; g.input.keys.ArrowLeft = p.x > tx + 0.35; g.input.keys.ArrowRight = p.x < tx - 0.35;
  g.step(dt);
}
document.getElementById('count').style.display = 'none';
const ph = g.phase; g.phase = 'boot'; g.post.render(g.scene, g.camera);
return { phase: ph, s: g.player.s | 0, kmh: g.player.v * 3.6 | 0, pr: g.renderer.getPixelRatio(), touch: g.input.isTouch, q: g.qName };
