// Draw calls and triangles for one frame of the live race (scene rendered directly, shadow passes included).
const dt = 1 / 60; g.startRace();
for (let i = 0; i < 360; i++) { g.input.keys.ArrowUp = true; g.step(dt); }
const r = g.renderer; g.fade = 1; r.info.autoReset = false; r.info.reset();
r.render(g.scene, g.camera);
const o = { track: g.def.name, q: g.qName, calls: r.info.render.calls, tris: r.info.render.triangles, geos: r.info.memory.geometries, tex: r.info.memory.textures, progs: r.info.programs.length };
r.info.autoReset = true; return o;
