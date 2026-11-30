// Start a race, run a few seconds, report the basics.
const dt = 1 / 60;
g.startRace();
for (let i = 0; i < 60 * (window.__secs || 8); i++) { g.input.keys.ArrowUp = true; g.step(dt); }
const p = g.player;
return { phase: g.phase, s: p.s | 0, kmh: p.v * 3.6 | 0, hp: p.health, maxHp: p.maxHealth, weapon: p.weapon, rank: g.rank(), rivals: g.rivals.map((r) => `${r.name}:${r.s | 0}:${r.weapon || '-'}`).join(' '), cars: g.traffic.cars.filter((c) => c.active).length, level: g.def.level, name: g.def.name };
