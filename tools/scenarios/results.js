const dt = 1 / 60; g.startRace();
for (let i = 0; i < 300; i++) { g.input.keys.ArrowUp = true; g.step(dt); }
g.player.s = g.track.finish - 150; g.stats.takedowns = 2; g.stats.near = 3;
for (let i = 0; i < 60 * 12 && g.phase !== 'results'; i++) { g.input.keys.ArrowUp = true; g.step(dt); }
const ph = g.phase; g.phase = 'boot'; g.post.render(g.scene, g.camera);
return { phase: ph };
