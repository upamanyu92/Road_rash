// Host lobby as the Android app would show it, using a stand-in bridge that reports two joined phones.
const ev = ['state|-1|hosting'];
window.RRNative = { btHost() {}, btScan() {}, btConnect() {}, btSend() {}, btClose() {}, btPoll() { return ev.splice(0).join('\n'); } };
g.hud.mpKind = 'bt'; g.save.name = 'UPAMANYU';
g.hud.lobbyOpen(); g.hud.lobbyAct('main');
ev.push('open|1|Pixel 8', 'msg|1|["hi","ROHAN",1]', 'open|2|Galaxy S23', 'msg|2|["hi","MEERA",2]');
for (let i = 0; i < 30; i++) g.step(1 / 60);
return { sub: document.getElementById('lobSub').textContent, list: [...document.querySelectorAll('#lobList div')].map((d) => d.textContent), btn: document.getElementById('lobMain').textContent };
