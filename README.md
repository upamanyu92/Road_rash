# Redline Riot

A 3D motorcycle combat racing game that runs in any modern browser, on desktop and phone.
It is an original game in the spirit of the 1990s bike-brawling racers: ten riders, open roads
with two-way traffic, fists, clubs and chains, and police who would like a word.

**Play it:** open `index.html`. It is a single self-contained file, so it also works from
GitHub Pages (Settings → Pages → deploy from the `main` branch root) with no build step.

## What is in it

- **Four routes**, each generated from a seed: a sea-cliff highway at golden hour, a red-rock
  desert at noon, a misty pine forest at dawn, and a rain-soaked city at midnight.
- **Nine rivals** with different speed, temper and weapons, plus motorcycle police.
- **Combat**: punch and kick whoever is beside you, grab weapons out of rivals' hands,
  kick people into traffic.
- **Crashes**: hit a car or a tree and the rider is thrown, tumbles, and runs back to the bike.
- **Three bikes** to buy with prize money; later routes need the faster ones.
- **Race-day presentation**: a five-light start, painted grid, grandstand and fenced spectator
  zones with sponsor boards, kerbs and straw bales on the bends, a live interval panel,
  sector times against your best, and a classification sheet at the flag.
- **Riding that asks something of you**: bends push the bike wide with the square of speed,
  steering gets heavier the faster you go, the rider hangs off the inside, and tucking in
  behind another bike gives a slipstream tow.
- **Touch, keyboard and gamepad** controls. Phones get automatic throttle by default.

Nothing is downloaded at run time. Geometry, textures, sky, weather, sound effects and the
music loop are all generated in code when a route loads, and the two UI typefaces are embedded
in the page.

**Android:** `android/` holds a wrapper app that packages the same file as an APK; see
[android/README.md](android/README.md).

## Controls

| Action | Keyboard | Touch | Gamepad |
| --- | --- | --- | --- |
| Steer | ← → or A D | ◀ ▶ | Left stick |
| Throttle | ↑ or W | automatic | RT |
| Brake | ↓ or S | BRAKE | LT |
| Punch / weapon | J or Z | PUNCH | X |
| Kick | K or X | KICK | A |
| Nitro | Shift or Space | N₂O | B / RB |
| Camera | C | CAM | Y |
| Pause | P or Esc | ❚❚ | Start |

Attacks pick their side automatically: whoever is closest beside you gets hit.

## Graphics

Rendering uses [three.js](https://threejs.org) with physically based materials, a scattering
sky that also lights the scene through an environment map, soft sun shadows, HDR bloom,
speed-dependent radial motion blur, sun glare, film grain and colour grading. Weather and
effects include rain streaks, drops on the lens, wheel spray, dust, sparks, exhaust flame and
lightning. A grass field is planted around the camera on the GPU, fog thickens in the hollows
and thins above eye level, and trees near the road get real trunks.

The **Graphics** button in the garage cycles Auto / Low / Medium / High / Ultra. Auto picks
Medium on touch devices and High elsewhere, and the game lowers its render resolution on the
fly if the frame rate drops.

## Project layout

```
index.html                 built game (commit this; it is what players open)
build.mjs                  bundles src/ into index.html with esbuild
src/main.js                game loop, race rules, camera
src/track.js               route generation, terrain, roadside scenery
src/sky.js                 sky, sun, clouds, environment lighting, height fog, rain, lightning
src/grass.js               camera-following grass field placed in the vertex shader
src/models.js              bike, rider and traffic geometry
src/bikers.js              player / rival / police simulation and animation
src/traffic.js             civilian cars
src/effects.js             particles and post-processing
src/textures.js            every texture, painted on canvases at load time
src/audio.js               synthesised engine, effects and music
src/hud.js, src/input.js   interface and controls
src/config.js              routes, bikes, rival roster (tune the game here)
tools/                     headless test scripts (need Chrome and Playwright)
android/                   Android wrapper app and its build script
licenses/                  licences of the bundled three.js and typefaces
```

## Building

```
npm install
npm run build     # minified index.html
npm run dev       # unminified, easier to debug
```

## Tests

`tools/simtest.mjs` runs a whole race headlessly with a simple autopilot and prints the
result and any runtime errors. `tools/run.mjs` runs the scenario scripts in
`tools/scenarios/` (crash and bust flow, route and quality switching, draw-call counts).

```
node tools/simtest.mjs 0 0 260                 # route 0, bike 0, up to 260 simulated seconds
node tools/run.mjs tools/scenarios/crash.js 2
```

## Licences of bundled work

The built `index.html` includes [three.js](https://threejs.org) (MIT) and the Teko and
Rajdhani typefaces (SIL Open Font License 1.1). Their licence texts are in `licenses/`.
