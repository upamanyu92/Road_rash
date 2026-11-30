// Multiplayer test without Bluetooth: N copies of the game in one browser, linked by the
// "local" transport (a BroadcastChannel), race each other. Checks the lobby, the synchronised
// start, how closely each copy tracks the others, blows landing across copies, and the finish.
// usage: node tools/mptest.mjs [players=2] [finishMetres=1800] [link=local|bt]
// link=bt swaps in a stand-in for the Android bridge (same calls and event lines as the Java side),
// so the page's Bluetooth code path is exercised too: search, device list, join.
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { readFileSync } from 'node:fs';
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/npm-tools/node_modules/playwright')); }
const N = +(process.argv[2] || 2), FIN = +(process.argv[3] || 1800), LINK = process.argv[4] || 'local';
const html = readFileSync('index.html');
const srv = createServer((q, r) => { r.writeHead(200, { 'content-type': 'text/html' }); r.end(html); }).listen(0, '127.0.0.1');
await new Promise((ok) => srv.once('listening', ok));
const url = `http://127.0.0.1:${srv.address().port}/?q=low` + (LINK === 'local' ? '&mp=local' : '');
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-sandbox', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows'] });
const ctx = await browser.newContext({ viewport: { width: 480, height: 270 } });
const errs = [], pages = [];
for (let i = 0; i < N; i++) {
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() === 'error') errs.push(`p${i} error: ` + m.text().slice(0, 300)); });
  page.on('pageerror', (e) => errs.push(`p${i} PAGEERROR: ` + (e.stack || e.message).slice(0, 900)));
  // only one tab of a browser is ever in front, and the others get no animation frames: run every copy off a timer instead
  await page.addInitScript(() => { window.requestAnimationFrame = (fn) => setTimeout(() => fn(performance.now()), 16); });
  if (LINK === 'bt') await page.addInitScript((i) => {
    // window.RRNative as MainActivity.Bt provides it: btHost/btScan/btConnect/btSend/btPoll/btClose and "kind|peer|text" event lines
    const ch = new BroadcastChannel('fake-bt'), ev = [], addr = 'AA:BB:CC:00:00:0' + i, peers = {};
    let role = null, host = null;
    const emit = (k, p, t) => ev.push(k + '|' + p + '|' + t);
    ch.onmessage = ({ data: m }) => {
      if (m.k === 'who' && role === 'host') ch.postMessage({ k: 'here', addr, name: 'Phone ' + (i + 1) });
      else if (m.k === 'here' && role === 'scan') emit('device', -1, m.addr + '|' + m.name + '|0');
      else if (m.k === 'conn' && role === 'host' && m.to === addr) { let s = 1; while (peers[s]) s++; if (s > 3) return; peers[s] = m.from; ch.postMessage({ k: 'ok', to: m.from, from: addr }); emit('open', s, 'Phone'); }
      else if (m.k === 'ok' && m.to === addr) { host = m.from; emit('open', 0, 'Host phone'); }
      else if (m.k === 'line' && m.to === addr) { if (role === 'host') { for (const s in peers) if (peers[s] === m.from) emit('msg', s, m.d); } else emit('msg', 0, m.d); }
      else if (m.k === 'gone') { if (role === 'host') { for (const s in peers) if (peers[s] === m.from) { delete peers[s]; emit('close', s, ''); } } else if (m.from === host) { host = null; emit('close', 0, ''); } }
    };
    window.RRNative = {
      btHost() { role = 'host'; emit('state', -1, 'hosting'); },
      btScan() { role = 'scan'; emit('state', -1, 'scanning'); ch.postMessage({ k: 'who' }); setTimeout(() => emit('state', -1, 'scandone'), 1500); },
      btConnect(a) { emit('state', -1, 'connecting'); ch.postMessage({ k: 'conn', to: a, from: addr }); },
      btSend(peer, line) { if (role === 'host') { for (const s in peers) if (peer < 0 || +s === peer) ch.postMessage({ k: 'line', to: peers[s], from: addr, d: line }); } else if (host) ch.postMessage({ k: 'line', to: host, from: addr, d: line }); },
      btPoll() { return ev.splice(0).join('\n'); },
      btClose() { ch.postMessage({ k: 'gone', from: addr }); role = null; host = null; ev.length = 0; },
    };
  }, i);
  await page.addInitScript((i) => { try { localStorage.setItem('redline-riot-v1', JSON.stringify({ cash: 0, bikes: [true, true, true, true, true], bike: 2, track: 1, cleared: 6, weapons: { bat: true, katana: true }, weapon: i === 1 ? 'katana' : 'bat', name: 'P' + (i + 1), quality: 'low', muted: true, music: false })); } catch (e) {} }, i);
  await page.goto(url);
  await page.waitForFunction(() => window.__rr && window.__rr.phase === 'menu', null, { timeout: 120000 });
  // no drawing: the test only needs the simulation, and software rendering would starve it
  await page.evaluate(() => { const g = window.__rr; g.post.render = () => {}; g.log = []; const m = g.hud.message.bind(g.hud); g.hud.message = (t, k) => { g.log.push(t); m(t, k); }; });
  pages.push(page);
}
const all = (fn, arg) => Promise.all(pages.map((p) => p.evaluate(fn, arg)));
const out = {};
// lobby
await pages[0].evaluate((k) => { window.__rr.hud.lobbyOpen(); window.__rr.hud.lobbyAct('main'); return k; }, LINK);
for (let i = 1; i < N; i++) {
  await pages[i].evaluate(() => { window.__rr.hud.lobbyOpen(); window.__rr.hud.lobbyAct('alt'); });
  if (LINK === 'bt') {       // the host shows up in the search list: tap it
    await pages[i].waitForFunction(() => document.querySelectorAll('#lobList button').length > 0, null, { timeout: 15000 });
    if (i === 1) out.search = await pages[i].evaluate(() => ({ sub: document.getElementById('lobSub').textContent, list: [...document.querySelectorAll('#lobList button')].map((b) => b.textContent) }));
    await pages[i].evaluate(() => document.querySelector('#lobList button').click());
  }
}
await pages[0].waitForFunction((n) => window.__rr.net.players.length === n, N, { timeout: 20000 });
await pages[N - 1].waitForFunction((n) => window.__rr.net.players.length === n && window.__rr.net.myId > 0, N, { timeout: 20000 });
out.lobby = await all(() => { const n = window.__rr.net; return { me: n.myId, players: n.players.map((p) => p.name).join(','), level: n.level, sub: document.getElementById('lobSub').textContent.slice(0, 60) }; });
// start
out.hostButton = await pages[0].evaluate(() => document.getElementById('lobMain').textContent);
await pages[0].evaluate(() => document.getElementById('lobMain').click());
await Promise.all(pages.map((p) => p.waitForFunction(() => window.__rr.mp && window.__rr.mp.live && window.__rr.phase === 'countdown', null, { timeout: 90000 })));
await all((fin) => { const g = window.__rr; g.track.finish = fin;
  // crude autopilot so every copy actually races
  g.auto = setInterval(() => { const p = g.player; let tx = p.id % 2 ? 1.4 : -1.2;
    for (const c of g.traffic.cars) { if (!c.active) continue; const ds = c.s - p.s, rel = p.v - c.v; if (ds > -3 && ds < 20 + rel * 2.2 && Math.abs(c.x - tx) < c.halfW + 1.5) tx = c.dir > 0 ? c.x - c.halfW - 1.7 : c.x + c.halfW + 1.9; }
    g.input.keys.ArrowUp = true; g.input.keys.ArrowLeft = p.x > tx + 0.35; g.input.keys.ArrowRight = p.x < tx - 0.35; }, 30); }, FIN);
out.start = await all(() => { const g = window.__rr; return { id: g.player.id, grid: [g.player.s | 0, g.player.x], rivals: g.rivals.length, humans: g.humans.length, cops: g.cops.length, offsetMs: Math.round(g.net.offset * 1000), rttMs: Math.round(g.net.rtt * 1000) }; });
await Promise.all(pages.map((p) => p.waitForFunction(() => window.__rr.phase === 'race', null, { timeout: 30000 })));
{ const c = await all(() => window.__rr.clock() - (performance.timeOrigin + performance.now()) / 1000); out.clockSpreadMs = Math.round((Math.max(...c) - Math.min(...c)) * 1000); }
// tracking: every copy's view of every rider, sampled together, compared with the owner's own value
const errsS = [];
for (let k = 0; k < 6; k++) {
  await pages[0].waitForTimeout(1500);
  const snap = await all(() => { const g = window.__rr, o = { t: g.clock(), me: g.player.id }; for (const b of g.bikers) o[b.id] = [b.s, b.x, b.v, b.remote ? 1 : 0]; return o; });
  for (const a of snap) for (const b of snap) {
    if (a === b) continue;
    // a's own rider as seen by b, corrected for the time between the two samples
    const mine = a[a.me], seen = b[a.me];
    errsS.push(Math.abs(seen[0] - (mine[0] + mine[2] * (b.t - a.t))));
  }
  if (k === 2) out.aiView = snap.map((s) => `p${s.me}: ` + [4, 5, 6].map((id) => Math.round(s[id][0])).join('/'));
}
errsS.sort((x, y) => x - y);
out.trackErrM = { median: +errsS[errsS.length >> 1].toFixed(2), p90: +errsS[Math.floor(errsS.length * 0.9)].toFixed(2), max: +errsS[errsS.length - 1].toFixed(2), n: errsS.length };
// a blow across copies: rider 1 pulls alongside the host's rider and swings a katana. First a wounding blow, then the lethal one.
const swing = () => pages[1].evaluate(() => { const g = window.__rr, p = g.player, t = g.byId[0]; clearInterval(g.auto); p.state = 'ride'; p.s = t.s; p.x = t.x + 1.2; p.v = t.v; p.inv = 0; t.inv = 0; p.atk = null; p.atkCd = 0; p.attack('punch', -1); });
const before = await pages[0].evaluate(() => { const p = window.__rr.player; p.maxHealth = 400; p.health = 400; return p.health; });
await swing(); await pages[0].waitForTimeout(700);
const mid = await pages[0].evaluate(() => { const p = window.__rr.player, h = Math.round(p.health); p.health = 1; return h; });
await swing(); await pages[0].waitForTimeout(1500);
out.hit = { hpBefore: before, hpAfterFirst: mid,
  attackerSaw: await pages[1].evaluate(() => window.__rr.log.slice(-3)),
  victim: await pages[0].evaluate(() => ({ hp: Math.round(window.__rr.player.health), state: window.__rr.player.state, dead: window.__rr.player.dead, phase: window.__rr.phase, kind: window.__rr.endKind, log: window.__rr.log.slice(-2) })) };
if (N > 2) out.thirdSaw = await pages[2].evaluate(() => { const b = window.__rr.byId[0]; return { state: b.state, dead: b.dead, hp: b.health }; });
// let everyone still riding finish
await Promise.all(pages.map((p, i) => p.waitForFunction(() => window.__rr.phase === 'results', null, { timeout: 180000 }).catch(() => errs.push(`p${i} never reached results`))));
await pages[0].waitForTimeout(1500);
out.results = await all(() => { const g = window.__rr; return { title: document.getElementById('resTitle').textContent, kind: g.endKind, cls: [...document.querySelectorAll('#resClass tr')].map((r) => r.textContent).join(' | '), retry: !document.getElementById('resRetry').classList.contains('hide'), cash: g.save.cash, cleared: g.save.cleared }; });
// a client leaves; then the host closes
if (N > 2) { await pages[2].evaluate(() => window.__rr.mpClose()); await pages[0].waitForTimeout(800); out.afterLeave = await pages[0].evaluate(() => ({ players: window.__rr.net.players.length, out: window.__rr.byId[2].out })); }
await pages[0].evaluate(() => window.__rr.mpClose());
await pages[1].waitForFunction(() => !window.__rr.mp && window.__rr.phase === 'menu', null, { timeout: 30000 }).catch(() => errs.push('client did not return to the garage'));
out.afterClose = await all(() => ({ phase: window.__rr.phase, mp: !!window.__rr.mp, net: !!window.__rr.net, rivals: window.__rr.rivals.length, notice: document.getElementById('notice').textContent }));
console.log(JSON.stringify(out, null, 1));
if (errs.length) console.log('ERRORS:\n' + [...new Set(errs)].slice(0, 20).join('\n'));
await browser.close(); srv.close();
