// Ride off the road into scenery, then sit still next to a cop: exercises wipeout, remount and bust.
const dt = 1 / 60, log = [], states = [];
const msg = g.hud.message.bind(g.hud); g.hud.message = (t, k) => { log.push(`${g.raceT.toFixed(1)}s ${t}`); msg(t, k); };
g.startRace();
let t = 0, last = '';
const p = g.player;
while (t < 12) { g.input.keys.ArrowUp = true; g.input.keys.ArrowRight = t > 6; g.step(dt); t += dt; if (p.state !== last) { last = p.state; states.push(`${t.toFixed(1)}:${last}@x${p.x.toFixed(1)}`); } }
g.input.keys.ArrowRight = false;
while (t < 30) { g.input.keys.ArrowUp = p.state === 'ride' && t > 22; g.step(dt); t += dt; if (p.state !== last) { last = p.state; states.push(`${t.toFixed(1)}:${last}@x${p.x.toFixed(1)}`); } }
const afterCrash = { dmg: Math.round(p.dmg), crashes: p.crashes, v: Math.round(p.v), state: p.state };
// teleport far enough for the police to spawn, then stop
p.s = g.track.finish * 0.3; p.v = 30;
for (let i = 0; i < 60 * 25 && g.phase === 'race'; i++) { g.input.keys.ArrowUp = false; g.input.keys.ArrowDown = true; g.step(dt); t += dt; }
return { states, afterCrash, phase: g.phase, kind: g.endKind, log };
