# Redline Riot

A 3D motorcycle combat racing game for Android, made with Godot 4 (GDScript, Mobile renderer).
It is an original game in the spirit of the 1990s bike-brawling racers: ten riders, open roads
with two-way traffic, fists, clubs and chains, and police who would like a word.

Everything is generated in code: no image, model or audio files, nothing downloaded at run time,
no internet permission. The two UI typefaces are the only assets.

The game is in [`game/`](game). Up to version 1.3 it was a three.js page in a WebView; those sources
(`src/`, `index.html`, `android/`) are kept as the reference the port is checked against. See
[The 1.x web version](#the-1x-web-version). GitHub Pages serves `/docs`: the landing page and the
[privacy policy](docs/privacy.html) Google Play links to.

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
- **Touch, tilt, gamepad and keyboard** controls, with haptics. Phones get a GAS button; automatic
  throttle and tilt steering are in the settings. **CONTROLS** (garage or pause menu) opens a customiser: drag any touch
  button where you want it, and set size, colour, opacity, shadow, glow and a press effect
  (steady, breathe, flash, ripple), per button or for all. It is saved with your progress.

**Google Play:** `store/` holds the listing text, graphics, screenshots and Console answers; see
[store/README.md](store/README.md).

## Controls

| Action | Keyboard | Touch | Gamepad |
| --- | --- | --- | --- |
| Steer | ← → or A D | ◀ ▶, or tilt the phone | Left stick or D-pad |
| Throttle | ↑ or W | GAS | RT |
| Brake | ↓ or S | BRAKE | LT |
| Hit (fist or held weapon) | J or Z | PUNCH / SWING | X |
| Kick | K or X | KICK | A |
| Nitro | Shift or Space | N₂O | B / RB |
| Camera | C | CAM | Y |
| Pause | P or Esc | ❚❚ | Start |

Attacks pick their side automatically: whoever is closest beside you gets hit.

## Multiplayer

Version 2 speaks the same Bluetooth protocol as 1.x, but everyone in a race should run the same version.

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

What has and has not been tested: the session logic is tested with three copies linked inside one
process over a slow in-memory link (`game/tests/net_test.gd`). The Bluetooth code itself
(`tools/android/plugin/RiotLink.java`) compiles and is called correctly, but **has not been run on
real phones**.

## Graphics

| | Low | Medium | High | Ultra |
| --- | --- | --- | --- | --- |
| Target | 30 fps | 60 fps | 60 fps | 60 fps |
| 3D resolution (falls when frames run long) | 72–50 % | 82–55 % | 100–60 % | 100–70 % |
| ... but never more lines than | 780 | 900 | 1080 | 1440 |
| Antialiasing | – | FXAA | 2× MSAA + FXAA | 4× MSAA |
| Bikes and riders (share of triangles) | 30 % | 50 % | all | all |
| Storeys with real window surrounds, balconies, air conditioners | – | 1 | 3 | 5 |
| Patches of grass blades per 3 m of verge | – | 3 | 9 | 15 |
| Sun shadows | blobs only | 1024, 42 m | 1024, 60 m | 2048, 85 m |
| Surface relief, rooms behind the windows | – | yes | yes | yes |
| Wet road | sky and lamp streaks | + signs, shops and headlights mirrored one by one | mirror camera, half size | mirror camera, half size |
| Bloom | glow sprites | yes | yes | yes |
| Fog | height mist, per vertex | per pixel, 8 drifting wisps | 16 wisps, sun shafts | 24 wisps, sun shafts |
| Light beams (lamps + headlights) | 2 + 2, no depth fade | 4 + 4 | 6 + 6 | 8 + 8 |
| Rain: streaks / splashes | 600 / – | 1300 / 60 | 2400 / 140, drops on the lens | 3800 / 220, drops on the lens |
| Speed blur, rider kept sharp | – | – | 8 taps | 12 taps |
| Chain solver iterations / live chains | 4 / 1 | 8 / 2 | 12 / 3 | 16 / 5 |
| View distance | 560 m | 720 m | 900 m | 1200 m |

All of it is one table in `game/core/quality.gd`. **Auto** goes by the GPU, memory
and core count, and picks Medium when in doubt. It also learns: after a race that ran late for 20 seconds with the
resolution already at its lowest, it takes the next tier down, until the game is updated or the setting is changed by hand.
Every tier has the filmic tone curve, the teal-and-amber lookup table, a light vignette and grain, and
a field of view that opens with speed. *Motion: reduced* turns off the blur, the drops on the lens, most of the
camera roll and shake, and most of the field-of-view change.

How the look is made, all of it on the phone and none of it downloaded:

- **Materials.** Fifteen surfaces (brick, ashlar, asphalt, leather, paint ...) are baked at the first launch: one shader draws
  height, roughness and tone, a second derives slope and the shade of the hollows (`core/texlab.gd`, `shaders/bake_mat`, `bake_pbr`).
- **Streets.** Buildings are single boxes whose windows are recessed, with a room behind each, worked out in the shader
  (`shaders/facade`, `shop`); what sticks out of the wall is geometry (`world/street.gd`, `world/chunk.gd`).
- **Reflections.** High and Ultra draw the scene again from a camera mirrored in the road (`fx/mirror.gd`); there the bikes are
  simple stand-ins. Medium gives every sign, shop window and headlight an upside-down twin instead, drawn only where the stencil
  says "road" (`shaders/glint`).
- **Fog.** The Mobile renderer has no volumetric fog, so the shaders do it themselves, in closed form: mist that thins with height,
  light scattered around the sun, street light caught near the ground (`shaders/fog.gdshaderinc`), lamp cones as an exact integral
  along the line of sight (`shaders/beam`), wisps on soft cards (`shaders/mist`).
- **Grade.** A colour look-up table per mood, built from `core/look.gd`, after a filmic curve (`fx/grade.gd`).

A phone without usable Vulkan falls back to Godot's OpenGL renderer; there the game offers Low and
Medium only.

### Measuring it on a phone

Settings → **PERFORMANCE TEST → 10 MINUTES**. The game rides the selected level by itself and then
shows, minute by minute: frame rate, median / 95th / 99th percentile frame time, draw calls, GPU time,
render scale, Android's thermal status and the battery temperature. COPY puts the report on the
clipboard; the raw numbers are also in logcat under `RIOTBENCH`.

**No device numbers are recorded here yet.** Development used a software renderer, which says
nothing about phone frame rates. What a frame consists of does carry over (`survey=8` on levels 1, 3, 4, 11 and 24, shadows
and puddle mirror included; memory on level 4 at 1200 × 540):

| | Low | Medium | High | Ultra |
| --- | --- | --- | --- | --- |
| Draw calls a frame | 110–175 | 150–255 | 190–405 | 230–500 |
| Triangles a frame, typical | 60–95 k | 120–215 k | 280–460 k | 355–610 k |
| ... and at most, with the whole field on the grid | 130 k | 325 k | 660 k | 715 k |
| Graphics memory | 100 MB | 140 MB | 215 MB | 230 MB |

On High and Ultra the top of the range is the rain in the city, where the mirror draws the scene a second time. The web
version needed 290–490 draw calls for far less.

## Project layout

```
game/                      the Godot project
  main.gd                  owns everything: loading, the race loop, camera, screens
  sim/                     the race itself, no rendering: track, bikers, traffic, rules
  core/                    levels and tuning (config.gd), saves, quality tiers, texture baking
  world/                   sky and weather, roadside chunks, trees, buildings
  views/                   bike, rider and car meshes, posing, instanced drawing
  fx/                      chain, puddle mirror, light beams, mist, rain, grade, blur, particles, performance test
  ui/, input/, audio/, net/
  shaders/
  tests/                   see below
tools/test.sh              runs all the tests
tools/android/             release build, Play checks, the Bluetooth plugin
tools/parity/              dumps reference data from the 1.x game for the parity tests
```

## Running, testing, building

Open `game/` in Godot 4.8, or run `godot --path game`. Useful from a shell, after `--`:
`level=4 quality=high race=1`, `bench=60`, `shot=/tmp/a.png@6.5`, `survey=8` (draw calls and triangles at eight places along the level).

```
tools/test.sh quick        # no display needed
tools/test.sh all          # also plays the real app through its input events (needs xvfb and a Vulkan driver)
```

- `parity_world`, `parity_race`: levels, random numbers, terrain and eight seeded races against values
  dumped from the 1.x game. Every rider is compared every 20 frames.
- `flow_test`: garage, touch, tilt, gamepad, pause, losing focus, back button, a whole race, saving.
- `net_test`, `chain_test`, `quality_test`, `save_test`, `migrate_test` (reads a 1.x save out of a real Chromium database).
- `tools/android/smoke.sh`: the APK on real Android. CI runs it in an emulator on every pull request: it installs the
  last 1.x release, changes a setting, updates to the new build and checks the save, the first race, the back button,
  going to the background and coming back. It works on a phone over `adb` as well.

**Every merge to `main` is a new version.** The *Android APK and AAB* workflow runs the tests, numbers the
build (`versionCode` = 1000 + commits on `main`, `versionName` = `<game/VERSION>.<commits>`), signs it with the
upload key from the repository secrets, checks it against Play's rules and publishes a GitHub release with the
`.aab` and an `.apk`. Pull requests get the same tests and a test APK as an artifact of the run.

**Test builds have everything open.** An APK from a pull request (version `2.0.14-test15`) starts with every level, bike
and weapon unlocked. It keeps its own save, which starts as a copy of the career; the career itself is not touched and is
back when a release is installed over it. Releases keep the locked progression.

On your own machine, with a JDK 17+, the Android SDK (platform 36, the NDK named in Godot's template) and
your upload key:

```
tools/android/setup-godot.sh
KEYSTORE=upload.jks KS_ALIAS=upload KS_PASS=... KEY_PASS=... tools/android/build.sh
```

The application ID is `io.github.upamanyu92.redlineriot`, minSdk 24, targetSdk 36, arm64-v8a only.

## The 1.x web version

`src/` builds to `index.html` with `npm install && npm run build`; `android/` is the WebView wrapper that
carried it. Nothing in the app uses them any more. They are here because `tools/parity/` runs that code to
produce the numbers the port must match. A 1.x save game is taken over the first time version 2 starts.

## Licences of bundled work

The app includes the [Godot Engine](https://godotengine.org/license) (MIT) and the Teko and Rajdhani
typefaces (SIL Open Font License 1.1); the web version also includes [three.js](https://threejs.org) (MIT).
Licence texts are in `licenses/` and `game/assets/fonts/`.
