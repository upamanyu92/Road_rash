// Confirms the embedded typefaces load without any network access.
await document.fonts.ready;
for (let i = 0; i < 20; i++) g.step(1 / 60);
const ph = g.phase; g.phase = 'boot'; g.post.render(g.scene, g.camera);
return { teko: document.fonts.check('700 40px Teko'), rajdhani: document.fonts.check('600 16px Rajdhani'), faces: [...document.fonts].filter((f) => f.status === 'loaded').length, externalLinks: document.querySelectorAll('link[href^="http"]').length };
