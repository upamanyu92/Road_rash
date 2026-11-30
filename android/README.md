# Redline Riot for Android

A thin Android wrapper around the game. The whole game is the single `index.html`
built at the repository root; this project puts it in `assets/` and shows it in a
full-screen WebView. The app needs no permissions and no network.

**Status:** the sources here have been syntax-checked but an APK has not yet been
built from them or run on a device.

## What the wrapper does

- Loads `file:///android_asset/index.html` in a WebView with JavaScript and
  local storage on (the save game lives in local storage).
- Hides the system bars, keeps the screen on, follows the way the phone is held.
- Back button: pauses a race; pressed again it returns to the garage; from the
  garage it leaves the app.
- Pauses the race and silences the audio when the app goes to the background.
- Keeps the system's edge-swipe gestures off the on-screen controls (Android 10+).

Requires Android 7.0 (API 24) or later with an up-to-date Android System WebView.

## Building

### On GitHub

`.github/workflows/android-apk.yml` builds the APK on a GitHub runner.

- **Actions → Android APK → Run workflow** produces the APK as a downloadable
  artifact of the run.
- Pushing a tag such as `v1.1` also creates a release with the APK attached.

Signing: add the repository secrets `ANDROID_KEYSTORE_BASE64` (your keystore,
base64-encoded), `ANDROID_KS_ALIAS` and `ANDROID_KS_PASS` to sign every build
with your own key. Without them each run signs with a one-off key, which is fine
for a first install, but a later build then will not install over it.

### On your machine

With Node, a JDK and the Android SDK (platform 34 and any recent build-tools):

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
