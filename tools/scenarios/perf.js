// Counts draw calls / triangles for one in-race frame.
const dt = 1 / 60; g.startRace();
for (let i = 0; i < 600; i++) { g.input.keys.ArrowUp = true; const p = g.player; g.input.keys.ArrowLeft = p.x > 0.8; g.input.keys.ArrowRight = p.x < 0.2; g.step(dt); }
const ri = g.renderer.info; ri.autoReset = false; ri.reset();
const t0 = performance.now(); g.post.render(g.scene, g.camera); g.renderer.getContext().finish(); const ms = performance.now() - t0;
const out = { calls: ri.render.calls, tris: ri.render.triangles, lines: ri.render.lines, points: ri.render.points, geos: ri.memory.geometries, tex: ri.memory.textures, progs: ri.programs.length, frameMsSoftware: Math.round(ms) };
ri.autoReset = true; document.getElementById('count').style.display = 'none';
const ph = g.phase; g.phase = 'boot'; g.post.render(g.scene, g.camera);
return out;
