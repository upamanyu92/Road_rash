// A brand-new save: only level 1 open, no weapons. Win it and check that level 2 and its perk unlock.
const dt = 1 / 60, out = {};
out.fresh = { cleared: g.save.cleared, track: g.sel.track, cash: g.save.cash, weapons: Object.keys(g.save.weapons), autoGas: g.input.autoGas, btn: document.getElementById('btnStart').textContent,
  open: document.querySelectorAll('#trackList .card:not(.lock)').length, perkLine: document.getElementById('nextPerk').textContent,
  weaponCards: [...document.querySelectorAll('#weaponList .card')].map((c) => c.querySelector('b').textContent + ': ' + c.querySelector('span').textContent) };
g.selectTrack(5); out.lockedPick = g.sel.track;
g.selectWeapon('chain'); out.lockedWeapon = { btn: document.getElementById('btnStart').textContent, disabled: document.getElementById('btnStart').disabled }; g.pressStart(); out.stillMenu = g.phase;
g.selectWeapon(null);
const race = () => { let t = 0; while (t < 300 && g.phase !== 'results') {
  const p = g.player; let tx = 0.4;
  for (const c of g.traffic.cars) { if (!c.active) continue; const ds = c.s - p.s, rel = p.v - c.v; if (ds > -3 && ds < 20 + rel * 2.2 && Math.abs(c.x - tx) < c.halfW + 1.5) tx = c.dir > 0 ? c.x - c.halfW - 1.7 : c.x + c.halfW + 1.9; }
  g.input.keys.ArrowUp = true; g.input.keys.ArrowLeft = p.x > tx + 0.35; g.input.keys.ArrowRight = p.x < tx - 0.35; g.input.keys.ShiftLeft = p.nitro > 0.9;
  g.step(dt); t += dt; } };
g.pressStart(); out.startHp = g.player.maxHealth; out.startWeapon = g.player.weapon; race();
const sheet = () => ({ title: document.getElementById('resTitle').textContent, sub: document.getElementById('resSub').textContent, rows: [...document.querySelectorAll('#resRows tr')].map((r) => r.textContent),
  perk: document.getElementById('resPerk').textContent, next: !document.getElementById('resNext').classList.contains('hide'), cleared: g.save.cleared, cash: g.save.cash });
out.level1 = sheet();
g.nextRoute(); await new Promise((r) => setTimeout(r, 2500));
out.level2 = { phase: g.phase, level: g.def.level, name: g.def.name, armed: g.rivals.filter((r) => r.weapon).map((r) => r.name + ':' + r.weapon) };
race(); out.level2res = sheet();
// buy the chain that level 2 unlocked, if the purse allows
g.toMenu(); g.save.cash = Math.max(g.save.cash, 2500); g.selectWeapon('chain'); out.shop = { btn: document.getElementById('btnStart').textContent }; g.pressStart();
out.bought = { owned: g.save.weapons, inHand: g.save.weapon, cash: g.save.cash, btn: document.getElementById('btnStart').textContent };
return out;
