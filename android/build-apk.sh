#!/usr/bin/env bash
# Builds a signed, installable APK without Gradle:
#   javac -> dex -> aapt2 (resources + manifest + assets) -> zipalign -> sign
#
# With the Android SDK installed, only ANDROID_HOME and a keystore are needed:
#   ANDROID_HOME=~/Android/Sdk KEYSTORE=my.jks KS_ALIAS=key KS_PASS=secret android/build-apk.sh
#
# Each tool can also be pointed at a standalone copy: ANDROID_JAR, AAPT2,
# DX_JAR (dx instead of d8) and UBER_APK_SIGNER (uber-apk-signer instead of
# zipalign + apksigner). See android/README.md.
set -euo pipefail
cd "$(dirname "$0")"

API="${API:-36}"
BUILD_TOOLS="${BUILD_TOOLS:-${ANDROID_HOME:+$(ls -d "$ANDROID_HOME"/build-tools/* 2>/dev/null | sort -V | tail -1)}}"
ANDROID_JAR="${ANDROID_JAR:-${ANDROID_HOME:-}/platforms/android-$API/android.jar}"
AAPT2="${AAPT2:-$BUILD_TOOLS/aapt2}"
: "${KEYSTORE:?set KEYSTORE to a .jks/.p12 file (create one with keytool -genkeypair)}"
: "${KS_ALIAS:?set KS_ALIAS}" "${KS_PASS:?set KS_PASS}"
[ -f "$ANDROID_JAR" ] || { echo "android.jar not found: $ANDROID_JAR" >&2; exit 1; }
[ -f ../index.html ] || { echo "build the game first: npm run build" >&2; exit 1; }

VERSION=$(sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p' AndroidManifest.xml)
OUT=build
rm -rf "$OUT"; mkdir -p "$OUT/classes" "$OUT/assets" "$OUT/dex"

echo "- compiling Java"
javac -Xlint:-options --release 8 -classpath "$ANDROID_JAR" -d "$OUT/classes" $(find src -name '*.java')

echo "- converting to dex"
if [ -n "${DX_JAR:-}" ]; then
  java -cp "$DX_JAR" com.android.dx.command.Main --dex --min-sdk-version=24 --output="$OUT/dex/classes.dex" "$OUT/classes"
else
  "$BUILD_TOOLS/d8" --release --min-api 24 --lib "$ANDROID_JAR" --output "$OUT/dex" $(find "$OUT/classes" -name '*.class')
fi

echo "- packaging resources and the game"
cp ../index.html "$OUT/assets/index.html"
cat ../licenses/*.txt > "$OUT/assets/licenses.txt"
"$AAPT2" compile --dir res -o "$OUT/res.zip"
"$AAPT2" link -o "$OUT/unsigned.apk" -I "$ANDROID_JAR" --manifest AndroidManifest.xml -A "$OUT/assets" -0 arsc "$OUT/res.zip"
(cd "$OUT/dex" && zip -q -9 ../unsigned.apk classes.dex)

echo "- aligning and signing"
FINAL="$OUT/RedlineRiot-$VERSION.apk"
if [ -n "${UBER_APK_SIGNER:-}" ]; then
  java -jar "$UBER_APK_SIGNER" --apks "$OUT/unsigned.apk" --ks "$KEYSTORE" --ksAlias "$KS_ALIAS" --ksPass "$KS_PASS" --ksKeyPass "${KEY_PASS:-$KS_PASS}" --out "$OUT/signed" > "$OUT/sign.log"
  cp "$OUT"/signed/*-aligned-signed.apk "$FINAL"
else
  "$BUILD_TOOLS/zipalign" -f -p 4 "$OUT/unsigned.apk" "$OUT/aligned.apk"
  "$BUILD_TOOLS/apksigner" sign --ks "$KEYSTORE" --ks-key-alias "$KS_ALIAS" --ks-pass "pass:$KS_PASS" --key-pass "pass:${KEY_PASS:-$KS_PASS}" --out "$FINAL" "$OUT/aligned.apk"
fi
echo "done: $(cd "$(dirname "$FINAL")" && pwd)/$(basename "$FINAL")  ($(du -h "$FINAL" | cut -f1))"
