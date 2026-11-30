#!/usr/bin/env bash
# Builds the signed Android App Bundle (.aab) that Google Play wants, without Gradle:
#   javac -> d8 -> aapt2 (protobuf resources) -> zip the base module -> bundletool -> jarsigner
#
#   ANDROID_HOME=~/Android/Sdk KEYSTORE=upload.jks KS_ALIAS=upload KS_PASS=secret android/build-aab.sh
#
# BUNDLETOOL points at bundletool-all-*.jar; when unset the pinned release is downloaded.
# ANDROID_JAR, AAPT2 and DX_JAR work as in build-apk.sh.
set -euo pipefail
cd "$(dirname "$0")"

API="${API:-36}"
BUNDLETOOL_VERSION=1.18.1
BUNDLETOOL_SHA256=675786493983787ffa11550bdb7c0715679a44e1643f3ff980a529e9c822595c
BUILD_TOOLS="${BUILD_TOOLS:-${ANDROID_HOME:+$(ls -d "$ANDROID_HOME"/build-tools/* 2>/dev/null | sort -V | tail -1)}}"
ANDROID_JAR="${ANDROID_JAR:-${ANDROID_HOME:-}/platforms/android-$API/android.jar}"
AAPT2="${AAPT2:-$BUILD_TOOLS/aapt2}"
: "${KEYSTORE:?set KEYSTORE to your upload key (.jks); see android/make-keystore.sh}"
: "${KS_ALIAS:?set KS_ALIAS}" "${KS_PASS:?set KS_PASS}"
[ -f "$ANDROID_JAR" ] || { echo "android.jar not found: $ANDROID_JAR" >&2; exit 1; }
[ -f ../index.html ] || { echo "build the game first: npm run build" >&2; exit 1; }

VERSION=$(sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p' AndroidManifest.xml)
OUT=build/aab
rm -rf "$OUT"; mkdir -p "$OUT/classes" "$OUT/assets" "$OUT/dex" "$OUT/base"

if [ -z "${BUNDLETOOL:-}" ]; then
  BUNDLETOOL=build/bundletool-$BUNDLETOOL_VERSION.jar
  if [ ! -f "$BUNDLETOOL" ]; then
    echo "- downloading bundletool $BUNDLETOOL_VERSION"
    mkdir -p build
    curl -fsSL -o "$BUNDLETOOL" "https://github.com/google/bundletool/releases/download/$BUNDLETOOL_VERSION/bundletool-all-$BUNDLETOOL_VERSION.jar"
  fi
  echo "$BUNDLETOOL_SHA256  $BUNDLETOOL" | sha256sum -c - >/dev/null || { echo "bundletool checksum mismatch" >&2; exit 1; }
fi

echo "- compiling Java"
javac -Xlint:-options --release 8 -classpath "$ANDROID_JAR" -d "$OUT/classes" $(find src -name '*.java')

echo "- converting to dex"
if [ -n "${DX_JAR:-}" ]; then
  java -cp "$DX_JAR" com.android.dx.command.Main --dex --min-sdk-version=24 --output="$OUT/dex/classes.dex" "$OUT/classes"
else
  "$BUILD_TOOLS/d8" --release --min-api 24 --lib "$ANDROID_JAR" --output "$OUT/dex" $(find "$OUT/classes" -name '*.class')
fi

echo "- linking resources (protobuf format)"
cp ../index.html "$OUT/assets/index.html"
cat ../licenses/*.txt > "$OUT/assets/licenses.txt"
"$AAPT2" compile --dir res -o "$OUT/res.zip"
"$AAPT2" link --proto-format -o "$OUT/linked.zip" -I "$ANDROID_JAR" --manifest AndroidManifest.xml -A "$OUT/assets" "$OUT/res.zip"

echo "- assembling the base module"
(cd "$OUT/base" && unzip -q ../linked.zip && mkdir manifest dex && mv AndroidManifest.xml manifest/ && cp ../dex/classes.dex dex/)
(cd "$OUT/base" && zip -q -r -9 ../base.zip .)

echo "- building the bundle"
FINAL="build/RedlineRiot-$VERSION.aab"
rm -f "$FINAL"
java -jar "$BUNDLETOOL" build-bundle --modules="$OUT/base.zip" --output="$FINAL"

echo "- signing"
jarsigner -keystore "$KEYSTORE" -storepass "$KS_PASS" -keypass "${KEY_PASS:-$KS_PASS}" \
  -sigalg SHA256withRSA -digestalg SHA-256 "$FINAL" "$KS_ALIAS" >/dev/null
jarsigner -verify "$FINAL" | head -1
echo "done: $(cd "$(dirname "$FINAL")" && pwd)/$(basename "$FINAL")  ($(du -h "$FINAL" | cut -f1))"
