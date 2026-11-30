// Control customiser: open it, drag a button, change colour/size/glow, then check the result survives a reload of the save.
const a = window.__a || {}; const $ = (id) => document.getElementById(id);
g.toMenu(); for (let i = 0; i < 30; i++) g.step(1 / 60);
$('optC').click();
const out = { open: !$('ctlEd').classList.contains('hide') };
const gas = $('tGas'), r0 = gas.getBoundingClientRect(); out.gas0 = [Math.round(r0.left), Math.round(r0.top), Math.round(r0.width)];
const ev = (t, x, y) => new PointerEvent(t, { pointerId: 1, clientX: x, clientY: y, bubbles: true, cancelable: true });
gas.dispatchEvent(ev('pointerdown', r0.left + r0.width / 2, r0.top + r0.height / 2));
gas.dispatchEvent(ev('pointermove', 300, 250)); gas.dispatchEvent(ev('pointerup', 300, 250));
const r1 = gas.getBoundingClientRect(); out.gas1 = [Math.round(r1.left + r1.width / 2), Math.round(r1.top + r1.height / 2)];
out.gasPressedByDrag = g.input.touch.gas;
$('ceSize').value = 130; $('ceSize').dispatchEvent(new Event('input'));
$('ceSw').children[5].click(); $('ceGl').value = 80; $('ceGl').dispatchEvent(new Event('input'));
$('ceFx').children[1].click();
out.w = Math.round(gas.getBoundingClientRect().width); out.border = gas.style.getPropertyValue('--bd'); out.fx = $('touch').className;
out.saved = JSON.parse(localStorage.getItem('redline-riot-v1')).ctl.b.tGas;
if (a.shot) { return out; }
$('ceDone').click(); out.menuBack = !$('menu').classList.contains('hide'); out.touchHidden = $('touch').classList.contains('hide');
return out;
