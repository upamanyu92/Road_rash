#!/usr/bin/env bash
# Builds a release: numbers it, exports the App Bundle with Godot and Gradle, signs it with the upload key, and turns the
# same bundle into one APK for sideloading.
#
#   ANDROID_HOME=~/Android/Sdk JAVA_HOME=/path/to/jdk17 KEYSTORE=upload.jks KS_ALIAS=upload KS_PASS=... [KEY_PASS=...] tools/android/build.sh
#
# versionCode is 1000 + the number of commits, so every merge to main gets the next one. A second bundle from the same commit
# still gets a higher code than the last one built here. versionName is <game/VERSION>.<number of commits>.
# VERSION_CODE and VERSION_NAME override both. GODOT names the editor binary (default: ~/godot/godot, then godot on the PATH).
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${ANDROID_HOME:?set ANDROID_HOME to the Android SDK}" "${JAVA_HOME:?set JAVA_HOME to a JDK (17 or newer)}"
: "${KEYSTORE:?set KEYSTORE to your upload key (.jks); android/make-keystore.sh makes one}" "${KS_ALIAS:?set KS_ALIAS}" "${KS_PASS:?set KS_PASS}"
KEYSTORE="$(realpath "$KEYSTORE")"
GODOT="${GODOT:-$([ -x "$HOME/godot/godot" ] && echo "$HOME/godot/godot" || command -v godot || true)}"
[ -x "$GODOT" ] || { echo "Godot not found: run tools/android/setup-godot.sh or set GODOT" >&2; exit 1; }
VER="$(cat tools/android/GODOT_VERSION)"
case "$("$GODOT" --version)" in "$VER"*) ;; *) echo "this project is pinned to Godot $VER, found $("$GODOT" --version)" >&2; exit 1;; esac
BUILD="$PWD/build"; mkdir -p "$BUILD"

# ---- number it
if [ -z "${VERSION_CODE:-}" ]; then
  [ "$(git rev-parse --is-shallow-repository)" = false ] || { echo "shallow clone: the commit count would be wrong (git fetch --unshallow)" >&2; exit 1; }
  VERSION_CODE=$((1000 + $(git rev-list --count HEAD)))
  LAST="$(cat "$BUILD/last-version-code" 2>/dev/null || echo 0)"
  [ "$VERSION_CODE" -gt "$LAST" ] || VERSION_CODE=$((LAST + 1))
fi
VERSION_NAME="${VERSION_NAME:-$(tr -d '[:space:]' < game/VERSION).$((VERSION_CODE - 1000))}"
echo "Building Redline Riot $VERSION_NAME, versionCode $VERSION_CODE"

# ---- export
PRESET=game/export_presets.cfg
cp "$PRESET" "$BUILD/presets.keep"
trap 'cp "$BUILD/presets.keep" "$PRESET"; rm -f "$BUILD/presets.keep" game/version.txt' EXIT
sed -i "s#^version/code=.*#version/code=$VERSION_CODE#; s#^version/name=.*#version/name=\"$VERSION_NAME\"#" "$PRESET"
echo "$VERSION_NAME $VERSION_CODE" > game/version.txt
[ game/addons/riotlink/riotlink.aar -nt tools/android/plugin/RiotLink.java ] || tools/android/build-plugin.sh
"$GODOT" --headless --path game --import > "$BUILD/import.log" 2>&1 || { tail -40 "$BUILD/import.log"; exit 1; }
if [ "$(cat game/android/.build_version 2>/dev/null)" != "$VER" ]; then            # Godot's Gradle project, unpacked once
  rm -rf game/android; mkdir -p game/android/build
  unzip -qo "${GODOT_TEMPLATES:-$HOME/.local/share/godot/export_templates/$VER}/android_source.zip" -d game/android/build
  touch game/android/build/.gdignore; printf '%s' "$VER" > game/android/.build_version
  chmod +x game/android/build/gradlew
fi
OUT="$BUILD/RedlineRiot-$VERSION_NAME"
rm -f "$OUT".aab "$OUT".apk
for try in 1 2 3; do                                                                # Maven Central sometimes answers 429
  "$GODOT" --headless --path game --export-release Android "$OUT.aab" > "$BUILD/export.log" 2>&1 || true
  [ -s "$OUT.aab" ] && break
  grep -qE "429|Too Many Requests|timed out|Could not (GET|HEAD|resolve|download)" "$BUILD/export.log" && [ "$try" -lt 3 ] || { tail -80 "$BUILD/export.log"; exit 1; }
  echo "- a download failed, trying again"; sleep $((try * 30))
done

# ---- sign, and make the APK
. tools/android/bundletool.sh
"$JAVA_HOME/bin/jarsigner" -keystore "$KEYSTORE" -storepass "$KS_PASS" -keypass "${KEY_PASS:-$KS_PASS}" -sigalg SHA256withRSA -digestalg SHA-256 "$OUT.aab" "$KS_ALIAS" > /dev/null
rm -f "$BUILD/universal.apks"
"$JAVA_HOME/bin/java" -jar "$BUNDLETOOL" build-apks --mode=universal --bundle="$OUT.aab" --output="$BUILD/universal.apks" --aapt2="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)/aapt2" \
  --ks="$KEYSTORE" --ks-key-alias="$KS_ALIAS" --ks-pass="pass:$KS_PASS" --key-pass="pass:${KEY_PASS:-$KS_PASS}" > /dev/null
unzip -qjo "$BUILD/universal.apks" universal.apk -d "$BUILD" && mv "$BUILD/universal.apk" "$OUT.apk" && rm -f "$BUILD/universal.apks"
echo "$VERSION_CODE" > "$BUILD/last-version-code"

tools/android/check-release.sh "$OUT.aab" "$OUT.apk" "$VERSION_CODE" "$VERSION_NAME"
[ -z "${GITHUB_ENV:-}" ] || { echo "VERSION_CODE=$VERSION_CODE"; echo "VERSION_NAME=$VERSION_NAME"; } >> "$GITHUB_ENV"
echo
echo "versionCode $VERSION_CODE, versionName $VERSION_NAME"
ls -l "$OUT.aab" "$OUT.apk"
