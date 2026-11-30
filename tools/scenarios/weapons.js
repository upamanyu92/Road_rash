// Weapon rules: damage tiers, lethal blades, snatching, and being cut down yourself.
const dt = 1 / 60, out = {}, p = g.player;
g.startRace(); for (let i = 0; i < 60 * 5; i++) { g.input.keys.ArrowUp = true; g.step(dt); }
const beside = (r, side = 1) => { r.state = 'ride'; r.s = p.s; r.x = p.x + side * 1.2; r.v = p.v; r.inv = 0; r.atk = null; r.atkCd = 9; r.engT = 0; r.engCd = 99; p.inv = 0; p.atk = null; };
const swing = (who, type, side) => { who.atk = null; who.atkCd = 0; who.attack(type, side); for (let i = 0; i < 40; i++) g.step(dt); };
const R = g.rivals;
// 1. damage per blow for each weapon against a fresh rider
out.dmg = {};
for (const w of [null, 'chain', 'bat', 'machete', 'katana']) {
  const r = R[0]; r.dead = false; r.health = 1000; beside(r); p.setWeapon(w);
  const h0 = r.health; swing(p, 'punch', 1); out.dmg[w || 'fist'] = Math.round(h0 - r.health);
}
{ const r = R[0]; r.health = 1000; beside(r); const h0 = r.health; swing(p, 'kick', 1); out.dmg.kick = Math.round(h0 - r.health); }
// 2. a bat knocks a rider off but he gets back on; a katana ends his race
{ const r = R[1]; r.health = 20; beside(r, -1); p.setWeapon('bat'); swing(p, 'punch', -1); out.batKO = { state: r.state, dead: r.dead }; for (let i = 0; i < 60 * 9; i++) g.step(dt); out.batAfter = { state: r.state, dead: r.dead }; }
{ const r = R[2]; r.health = 20; beside(r, 1); p.setWeapon('katana'); swing(p, 'punch', 1); out.katanaKill = { state: r.state, dead: r.dead }; for (let i = 0; i < 60 * 6; i++) g.step(dt); out.katanaAfter = { state: r.state, dead: r.dead, lastInStandings: g.standings().indexOf(r) }; }
// 3. bare hands against an armed rider: keep punching until the weapon changes hands
{ const r = R[3]; p.setWeapon(null); r.setWeapon('machete'); let n = 0; while (!p.weapon && n < 40) { r.health = 1000; beside(r, 1); swing(p, 'punch', 1); n++; } out.snatch = { punches: n, mine: p.weapon, theirs: r.weapon }; }
// 4. an armed rider cuts the player down
{ const r = R[4]; r.setWeapon('katana'); p.health = p.maxHealth; let n = 0; const hp = [];
  while (g.phase === 'race' && n < 12) { beside(r, 1); swing(r, 'punch', -1); hp.push(Math.round(p.health)); n++; }
  for (let i = 0; i < 60 * 5 && g.phase !== 'results'; i++) g.step(dt);
  out.cutDown = { blows: n, hp, phase: g.phase, kind: g.endKind, title: document.getElementById('resTitle').textContent, sub: document.getElementById('resSub').textContent, rows: [...document.querySelectorAll('#resRows tr')].map((x) => x.textContent) }; }
return out;
