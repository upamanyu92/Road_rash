#!/usr/bin/env bash
# check-release.sh <bundle.aab> <app.apk> <versionCode> <versionName>: everything Google Play will look at, checked before uploading.
set -euo pipefail
cd "$(dirname "$0")/../.."
AAB="$(realpath "$1")"; APK="$(realpath "$2")"; CODE="$3"; NAME="$4"
BT="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)"
. tools/android/bundletool.sh
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
bad=0; ok() { echo "ok    $1"; }; no() { echo "FAIL  $1"; [ -z "${GITHUB_ACTIONS:-}" ] || echo "::error::$1"; bad=1; }
want() { if grep -qE -- "$2" "$1"; then ok "$3"; else no "$3"; fi; }
J="$JAVA_HOME/bin/java"
"$J" -jar "$BUNDLETOOL" validate --bundle="$AAB" > /dev/null && ok "bundle is valid"
"$J" -jar "$BUNDLETOOL" dump manifest --bundle="$AAB" > "$W/m.xml"
want "$W/m.xml" 'package="io.github.upamanyu92.redlineriot"' "application ID io.github.upamanyu92.redlineriot"
want "$W/m.xml" "android:versionCode=\"$CODE\"" "versionCode $CODE"
want "$W/m.xml" "android:versionName=\"$NAME\"" "versionName $NAME"
want "$W/m.xml" 'android:minSdkVersion="24"' "minSdkVersion 24"
want "$W/m.xml" 'android:targetSdkVersion="36"' "targetSdkVersion 36"
if grep -q 'android:debuggable="true"' "$W/m.xml"; then no "debuggable"; else ok "not debuggable"; fi
if grep -q 'android.permission.INTERNET' "$W/m.xml"; then no "asks for internet access"; else ok "no internet permission"; fi
abis="$(unzip -l "$AAB" | grep -oE 'base/lib/[^/]+' | sort -u | tr '\n' ' ')"
[ "$abis" = "base/lib/arm64-v8a " ] && ok "arm64-v8a only" || no "unexpected ABIs: $abis"
unzip -qo "$AAB" 'base/lib/*' -d "$W/a"
for so in $(find "$W/a" -name '*.so'); do
  align="$(readelf -lW "$so" | awk '/^ *LOAD/ {print $NF}' | sort -u | tr '\n' ' ')"
  [ "$align" = "0x4000 " ] && ok "$(basename "$so"): 16 KB pages" || no "$(basename "$so") is aligned to $align, not 0x4000"
done
"$JAVA_HOME/bin/jarsigner" -verify "$AAB" | grep -q "jar verified" && ok "bundle is signed" || no "bundle signature"
"$JAVA_HOME/bin/keytool" -printcert -jarfile "$AAB" | grep -E "Owner|SHA256:|Valid" | sed 's/^ */      /'
"$BT/apksigner" verify --min-sdk-version 24 "$APK" > /dev/null 2>&1 && ok "APK is signed" || no "APK signature"
"$BT/zipalign" -c -P 16 4 "$APK" > /dev/null && ok "APK is aligned for 16 KB pages" || no "APK alignment"
"$BT/aapt2" dump xmltree --file AndroidManifest.xml "$APK" > "$W/x.txt"          # (badging does not list aliases)
launcher="$(awk '/E: activity/ {n=""} /A: .*:name\(/ && n=="" {split($0,q,"\""); n=q[2]} /android.intent.category.LAUNCHER/ {print n}' "$W/x.txt")"
[ "$launcher" = "io.github.upamanyu92.redlineriot.MainActivity" ] && ok "one launcher entry, under the 1.x name" || no "launcher entries: $launcher"
size=$(stat -c %s "$AAB"); [ "$size" -lt 200000000 ] && ok "$((size / 1048576)) MB, under Play's 200 MB" || no "bundle too big"
exit $bad
