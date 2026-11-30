// Exercises teardown paths: route switching, quality cycling, pause, camera toggle, bike purchase.
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const until = async (fn, ms = 60000) => { const t0 = Date.now(); while (!fn()) { if (Date.now() - t0 > ms) throw new Error('timeout'); await wait(50); } };
const out = [];
for (const i of [1, 3, 2, 0]) { g.selectTrack(i); await until(() => g.phase === 'menu' && g.def.id); out.push('track ' + g.def.id + ' geos=' + g.renderer.info.memory.geometries + ' tex=' + g.renderer.info.memory.textures); }
for (let k = 0; k < 5; k++) { g.cycleQuality(); await until(() => g.phase === 'menu'); out.push('quality ' + g.qName + ' post=' + g.post.enabled); }
g.save.bikes = [true, false, false]; g.save.cash = 7000; g.selectBike(1); out.push('btn: ' + document.getElementById('btnStart').textContent);
g.pressStart(); out.push('after buy cash=' + g.save.cash + ' owned=' + g.save.bikes[1] + ' btn: ' + document.getElementById('btnStart').textContent + ' vmax=' + g.player.vmax);
g.pressStart(); out.push('phase ' + g.phase);
for (let i = 0; i < 400; i++) { g.input.keys.ArrowUp = true; g.step(1 / 60); }
g.togglePause(); out.push('paused=' + g.paused + ' sheet=' + !document.getElementById('pause').classList.contains('hide'));
const s0 = g.player.s; for (let i = 0; i < 30; i++) g.step(1 / 60); out.push('moved while paused: ' + (g.player.s - s0).toFixed(2));
g.togglePause(); g.toggleCam(); for (let i = 0; i < 200; i++) g.step(1 / 60);
out.push('cam=' + g.camMode + ' kmh=' + Math.round(g.player.v * 3.6));
document.getElementById('count').style.display = 'none';
g.phase = 'boot'; g.post.render(g.scene, g.camera);
return out;
