// Garage with a mid-game save: some levels cleared, a weapon owned, one selected for purchase.
g.save.cleared = 7; g.save.cash = 9400; g.save.weapons = { chain: true }; g.save.weapon = 'chain'; g.save.bikes = [true, true, false, false, false];
g.perks = (await 0, g.perks); g.save.best = { coast: 1, desert: 2, forest: 3 };
const a = window.__a || {};
g.sel.weapon = a.w === undefined ? 'bat' : a.w; g.sel.bike = a.bike || 0;
g.toMenu(); for (let i = 0; i < 90; i++) g.step(1 / 60);
if (a.lobby) g.hud.lobbyOpen();
return { btn: document.getElementById('btnStart').textContent, perk: document.getElementById('nextPerk').textContent, cards: document.querySelectorAll('#trackList .card').length, locked: document.querySelectorAll('#trackList .card.lock').length };
