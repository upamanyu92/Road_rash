# Redline Riot

A 3D motorcycle combat racing game that runs in any modern browser, on desktop and phone.
It is an original game in the spirit of the 1990s bike-brawling racers: ten riders, open roads
with two-way traffic, fists, clubs and chains, and police who would like a word.

**Play it:** open `index.html`. It is a single self-contained file. GitHub Pages serves the
`/docs` folder (Settings → Pages → *Deploy from a branch* → `main` → `/docs`): the landing page,
the [privacy policy](docs/privacy.html) and a playable copy at `docs/play/` (refreshed by `npm run build`).

## What is in it

- **24 levels.** The first four routes are hand-tuned (sea cliffs at golden hour, red-rock
  desert at noon, misty pine forest, rain-soaked city at midnight). The other twenty are
  generated from them: new layouts and seeds under sunset, storm, sandstorm, moonlight and
  night-storm skies, each longer, twistier and hillier than the last, with faster and
  better-armed rivals, more traffic and more police. Fog banks and rain squalls drift along
  the road, so visibility changes during a race.
- **Locked progression.** A level opens only when the one before it is cleared: a podium for
  levels 1–12, top two for 13–20, a win for 21–24.
- **Perks.** Clearing a level for the first time pays a bonus and unlocks one thing: a weapon
  tier in the shop, a new bike, more health, body armour, a bigger nitro bottle, sharper
  steering or a bigger cut of the prize money.
- **Weapons.** Chain, baseball bat, machete and katana, bought with winnings once their level
  is cleared. You start every race with only what you own. Fists and kicks do very little; a
  chain stings, a bat knocks riders off and keeps them down, and a machete or katana ends a
  rider's race for good — including yours. Punch an armed rider bare-handed and you may come
  away with their weapon for the rest of the race; they can do the same to you.
- **Nine rivals** who look like different people (builds, skin tones, leathers), carry
  whatever the level allows, and pick fights. Plus motorcycle police.
- **Riders built like people.** Arms and legs are solved from a small skeleton so every pose
  keeps human limb lengths; the rider tucks in at speed, sits up to brake, turns to look at
  whoever they are hitting, winds up and swings a weapon, and is thrown clear and slides
  when knocked off. There is a face behind the visor.
- **Crashes**: hit a car or a tree and the rider is thrown, slides, and runs back to the bike.
- **Five bikes** to buy with prize money; later levels need the faster ones.
- **Multiplayer for 2–4 riders over Bluetooth** in the Android app: one phone hosts, the
  others join, and AI riders fill the rest of the grid. See *Multiplayer* below.
- **Race-day presentation**: a five-light start, painted grid, grandstand and fenced spectator
  zones with sponsor boards, kerbs and straw bales on the bends, a live interval panel,
  sector times against your best, and a classification sheet at the flag.
- **Riding that asks something of you**: bends push the bike wide with the square of speed,
  steering gets heavier the faster you go, the rider hangs off the inside, and tucking in
  behind another bike gives a slipstream tow.
- **Touch, keyboard and gamepad** controls. Phones get a GAS button; automatic throttle is an
  option in the garage. **CONTROLS** (garage or pause menu) opens a customiser: drag any touch
  button where you want it, and set size, colour, opacity, shadow, glow and a press effect
  (steady, breathe, flash, ripple), per button or for all. It is saved with your progress.

Nothing is downloaded at run time. Geometry, textures, sky, weather, sound effects and the
music loop are all generated in code when a route loads, and the two UI typefaces are embedded
in the page.

**Android:** `android/` holds a wrapper app that packages the same file as an APK and as a Google Play
App Bundle; see [android/README.md](android/README.md). `store/` holds the Play listing text, graphics,
screenshots and Console answers; see [store/README.md](store/README.md).

## Controls

| Action | Keyboard | Touch | Gamepad |
| --- | --- | --- | --- |
| Steer | ← → or A D | ◀ ▶ | Left stick |
| Throttle | ↑ or W | GAS | RT |
| Brake | ↓ or S | BRAKE | LT |
| Hit (fist or held weapon) | J or Z | PUNCH / SWING | X |
| Kick | K or X | KICK | A |
| Nitro | Shift or Space | N₂O | B / RB |
| Camera | C | CAM | Y |
| Pause | P or Esc | ❚❚ | Start |

Attacks pick their side automatically: whoever is closest beside you gets hit.

## Multiplayer

Bluetooth play needs the Android app on every phone (a web page cannot open a
phone-to-phone Bluetooth link, so the browser version only explains this).

1. Host: pick the level and bike in the garage, then **MULTIPLAYER → HOST A RACE** and allow
   the Bluetooth prompts. The phone becomes visible to others for five minutes.
2. Everyone else: **MULTIPLAYER → JOIN A RACE**, wait for the host's phone to appear in the
   list and tap it. Phones that are already paired show up immediately.
3. Host presses **START** once at least two riders are in. Every phone loads the same level,
   the lights run off a shared clock, and AI riders fill the grid up to ten.

How it works: the host phone owns the world (AI riders and the shared clock) and every phone
owns its own rider. Positions are sent 12–15 times a second and smoothed in between; a blow
is sent to the phone that owns the victim, which decides the damage. Traffic is not sent at
all: every car's position is a function of the level seed and the shared clock, so all
phones see the same cars. There is no pausing, and no police, in a shared race. Multiplayer
races pay prize money but do not clear levels.

What has and has not been tested: the session logic is tested with two to four copies of the
game linked inside one browser (`tools/mptest.mjs`), including through a stand-in for the
Android bridge. The Bluetooth code itself (`android/…/MainActivity.java`) compiles in CI but
**has not been run on real phones**.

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
src/traffic.js             civilian cars on a seeded conveyor (identical on every phone)
src/net.js                 multiplayer session, and the Bluetooth / in-browser links under it
src/effects.js             particles and post-processing
src/textures.js            every texture, painted on canvases at load time
src/audio.js               synthesised engine, effects and music
src/hud.js, src/input.js   interface and controls
src/config.js              levels, moods, bikes, weapons, perks, rival roster (tune the game here)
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
node tools/run.mjs tools/scenarios/weapons.js  # damage tiers, lethal blades, snatching
node tools/mptest.mjs 4                        # four linked copies race each other
node tools/mptest.mjs 2 1500 bt                # same, through a stand-in for the Android bridge
```

To try multiplayer by hand without phones, serve `index.html` from any local web server and
open it in two tabs of one browser with `?mp=local` on the address; one tab hosts, the other
joins.

```
```

## Licences of bundled work

The built `index.html` includes [three.js](https://threejs.org) (MIT) and the Teko and
Rajdhani typefaces (SIL Open Font License 1.1). Their licence texts are in `licenses/`.
