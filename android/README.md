# Redline Riot 1.x for Android (kept for reference)

> The app is now the native Godot project in [`../game`](../game), built by [`../tools/android`](../tools/android).
> This WebView wrapper is no longer built or released. `make-keystore.sh` is still the way to make an upload key.

A thin Android wrapper around the game. The whole game is the single `index.html`
built at the repository root; this project puts it in `assets/` and shows it in a
full-screen WebView, and it carries the multiplayer link over Bluetooth. The app
has no internet access; its only permissions are the Bluetooth ones.

**Status:** the APK builds and passes signature and manifest checks in CI. It has
not been run on a device by the author, and the Bluetooth link in particular is
untested on real phones.

## What the wrapper does

- Loads `file:///android_asset/index.html` in a WebView with JavaScript and
  local storage on (the save game lives in local storage).
- Hides the system bars, keeps the screen on, follows the way the phone is held.
- Back button: pauses a race; pressed again it returns to the garage; from the
  garage it leaves the app.
- Pauses the race and silences the audio when the app goes to the background.
- Keeps the system's edge-swipe gestures off the on-screen controls (Android 10+).
- Gives the page a small Bluetooth bridge (`window.RRNative`) for 2–4 player races:
  classic Bluetooth serial sockets, one phone listening and up to three connecting.
  The page polls the bridge once a frame; nothing is pushed into the page from a
  Bluetooth thread.

### Bluetooth permissions

- Android 12 and newer: *Nearby devices* (`BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN`,
  `BLUETOOTH_ADVERTISE`), asked for the first time you host or join. Scanning is
  declared `neverForLocation`.
- Android 11 and older: `BLUETOOTH`, `BLUETOOTH_ADMIN`, and location, which those
  versions require before they will report nearby devices. Location must also be
  switched on while searching. Phones that are already paired can join without it.

Requires Android 7.0 (API 24) or later with an up-to-date Android System WebView.

## Building

### On GitHub

`.github/workflows/android-apk.yml` builds the APK on a GitHub runner.

- **Actions → Android APK and AAB → Run workflow** produces two downloadable artifacts: `RedlineRiot-apk`
  (to sideload) and `RedlineRiot-aab` (the App Bundle to upload to Google Play).
- **Every merge to `main` is a new version.** The workflow numbers itself: `versionCode` is 1000 plus the
  number of commits on `main`, `versionName` is `<android/VERSION>.<commit count>` (e.g. `1.3.57`). It builds
  both files and publishes a GitHub release `v1.3.57` with them attached (marked pre-release when no upload key
  is configured). Edit `android/VERSION` to start a new `major.minor`. The version numbers in
  `AndroidManifest.xml` are only used for local builds.

Signing: **for Google Play you need your own upload key.** Run `android/make-keystore.sh`, keep the `.jks`
safe, and add the four secrets it prints: the repository secrets `ANDROID_KEYSTORE_BASE64` (your keystore,
base64-encoded), `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` and `ANDROID_KEYSTORE_PASSWORD` to sign every build
with your own key. Without them each run signs with a one-off key, which is fine
for a first install, but a later build then will not install over it.

### On your machine

With Node, a JDK and the Android SDK (platform 36 and any recent build-tools):

```
npm ci && npm run build
keytool -genkeypair -keystore my.jks -alias key -keyalg RSA -keysize 2048 -validity 10000
ANDROID_HOME=~/Android/Sdk KEYSTORE=my.jks KS_ALIAS=key KS_PASS=... android/build-apk.sh
```

The APK is written to `android/build/RedlineRiot-<version>.apk`. The script does
not use Gradle: it runs `javac`, `d8`, `aapt2`, `zipalign` and `apksigner` directly.

## Layout

```
AndroidManifest.xml                         package, SDK levels, the one activity
src/.../MainActivity.java                   the WebView host
res/                                        launcher icon (see tools/make-icons.mjs) and app name
build-apk.sh                                the build
```

For the Play bundle, the same environment with `android/build-aab.sh` writes `android/build/RedlineRiot-<version>.aab`
(it downloads and checksum-checks bundletool 1.18.1 unless `BUNDLETOOL` points at a jar).

## Google Play

SDK levels: `minSdkVersion` 24 and `targetSdkVersion` 36 in `AndroidManifest.xml`. Play's automatic
protection needs min SDK 24 or higher, and new apps and updates must target API 36 from 31 August 2026.
The workflow fails if the bundle's manifest says anything else. Play needs a higher `versionCode` for every upload; the workflow guarantees that.
