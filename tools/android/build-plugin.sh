#!/usr/bin/env bash
# Compiles tools/android/plugin/RiotLink.java into game/addons/riotlink/riotlink.aar.
# Needs a JDK (17+), ANDROID_HOME with platforms;android-36, and Godot's Android templates.
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${ANDROID_HOME:?set ANDROID_HOME to the Android SDK}"
VER="$(cat tools/android/GODOT_VERSION)"
TPL="${GODOT_TEMPLATES:-$HOME/.local/share/godot/export_templates/$VER}"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
unzip -qo "$TPL/android_source.zip" 'libs/release/*.aar' -d "$W/src"
unzip -qo "$W"/src/libs/release/*.aar classes.jar -d "$W/godot"
mkdir -p "$W/classes" "$W/aar"
javac -nowarn -source 17 -target 17 -Xlint:-options -encoding UTF-8 -d "$W/classes" \
  -classpath "$ANDROID_HOME/platforms/android-36/android.jar:$W/godot/classes.jar" tools/android/plugin/RiotLink.java
(cd "$W/classes" && jar cf ../aar/classes.jar .)
cat > "$W/aar/AndroidManifest.xml" <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="io.github.upamanyu92.redlineriot.link">
    <uses-sdk android:minSdkVersion="24" />
    <application>
        <meta-data android:name="org.godotengine.plugin.v2.RiotLink" android:value="io.github.upamanyu92.redlineriot.RiotLink" />
    </application>
</manifest>
XML
: > "$W/aar/R.txt"
printf -- '-keep class io.github.upamanyu92.redlineriot.** { *; }\n' > "$W/aar/proguard.txt"
rm -f game/addons/riotlink/riotlink.aar
(cd "$W/aar" && jar cfM out.aar AndroidManifest.xml classes.jar R.txt proguard.txt) && mv "$W/aar/out.aar" game/addons/riotlink/riotlink.aar
ls -l game/addons/riotlink/riotlink.aar
