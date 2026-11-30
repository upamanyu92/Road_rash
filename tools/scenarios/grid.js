// Stop partway through the start-light sequence.
g.startRace();
for (let i = 0; i < 60 * (window.__secs || 2.9); i++) g.step(1 / 60);
const ph = g.phase; g.phase = 'boot'; g.post.render(g.scene, g.camera);
return { phase: ph, lights: g.cdShown };
