for (let i = 0; i < 20; i++) g.step(1 / 60);
const ph = g.phase; g.phase = 'boot'; g.post.render(g.scene, g.camera);
return { phase: ph, calls: g.renderer.info.render.calls };
