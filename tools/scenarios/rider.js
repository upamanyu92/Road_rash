// Close-up of a rider for checking the model. A='{"f":2.2,"r":1.6,"h":1.3,"who":0,"pose":"punchL","w":"katana","tuck":0}'
const a = window.__a || {}, T = {};
const b = a.who ? g.rivals[a.who - 1] : g.player;
if (a.w !== undefined) b.setWeapon(a.w);
g.step(1 / 60);
if (a.atk) { b.state = 'ride'; b.atk = { type: a.atk, side: a.side || 1, t: (a.f01 || 0.5) * 0.4, dur: 0.4, hit: true, weapon: a.atk === 'punch' ? b.weapon : null }; }
if (a.v) b.v = a.v;
for (let i = 0; i < (a.settle || 1); i++) { if (a.v) b.v = a.v; b.tuckW = a.tuck || 0; b.sync(0.0001, g.time, true); }
if (a.state) { b.crash('ko', 2); b.state = a.state; b.stT = 1; b.ry = 0.32; b.rang = a.rang || 0; b.sync(0.016, g.time, true); }
g.track.sample(b.s, T);
const P = b.model.root.position, f = a.f === undefined ? 2.2 : a.f, r = a.r === undefined ? 1.6 : a.r;
g.camera.position.set(P.x + T.tx * f + T.rx * r, P.y + (a.h || 1.3), P.z + T.tz * f + T.rz * r);
g.camera.up.set(0, 1, 0); g.camera.lookAt(P.x, P.y + (a.look || 1.0), P.z); g.camera.fov = a.fov || 38; g.camera.updateProjectionMatrix(); g.camera.updateMatrixWorld();
document.getElementById('menu').style.display = 'none';
g.fade = 1; if (g.post.enabled) g.post.u.uFade.value = 1;
g.phase = 'boot'; g.post.render(g.scene, g.camera);
return { name: b.name, weapon: b.weapon };
