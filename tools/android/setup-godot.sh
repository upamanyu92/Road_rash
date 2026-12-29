#!/usr/bin/env bash
# setup-godot.sh [editor]: puts the pinned Godot editor and Android build template in place (used by CI; harmless to run again).
# With "editor" it leaves the template out, which is all the tests need. Afterwards Godot runs from $GODOT_HOME (~/godot) and
# its settings point at the SDK and JDK.
set -euo pipefail
cd "$(dirname "$0")/../.."
VER="$(cat tools/android/GODOT_VERSION)"          # e.g. 4.8.stable
TAG="${VER/.stable/-stable}"
GODOT_HOME="${GODOT_HOME:-$HOME/godot}"
TPL="$HOME/.local/share/godot/export_templates/$VER"
BASE="https://github.com/godotengine/godot/releases/download/$TAG"
mkdir -p "$GODOT_HOME" "$TPL"
if [ ! -x "$GODOT_HOME/godot" ]; then
  curl -fsSL --retry 3 -o /tmp/godot.zip "$BASE/Godot_v${TAG}_linux.x86_64.zip"
  curl -fsSL -o /tmp/SHA512-SUMS.txt "$BASE/SHA512-SUMS.txt"
  (cd /tmp && grep "Godot_v${TAG}_linux.x86_64.zip\$" SHA512-SUMS.txt | sed "s#Godot_v.*#godot.zip#" | sha512sum -c -)
  unzip -qo /tmp/godot.zip -d "$GODOT_HOME" && mv "$GODOT_HOME/Godot_v${TAG}_linux.x86_64" "$GODOT_HOME/godot" && chmod +x "$GODOT_HOME/godot"
fi
if [ "${1:-}" != editor ] && [ ! -f "$TPL/android_source.zip" ]; then
  curl -fsSL --retry 3 -o /tmp/tpl.tpz "$BASE/Godot_v${TAG}_export_templates.tpz"
  [ -f /tmp/SHA512-SUMS.txt ] || curl -fsSL -o /tmp/SHA512-SUMS.txt "$BASE/SHA512-SUMS.txt"
  (cd /tmp && grep "Godot_v${TAG}_export_templates.tpz\$" SHA512-SUMS.txt | sed "s#Godot_v.*#tpl.tpz#" | sha512sum -c -)
  unzip -qjo /tmp/tpl.tpz templates/android_source.zip templates/version.txt -d "$TPL" && rm -f /tmp/tpl.tpz
fi
[ -n "${ANDROID_HOME:-}" ] && [ -n "${JAVA_HOME:-}" ] || { "$GODOT_HOME/godot" --version; exit 0; }
CFG="${XDG_CONFIG_HOME:-$HOME/.config}/godot"; mkdir -p "$CFG"
[ -f "$CFG/debug.keystore" ] || keytool -genkeypair -keystore "$CFG/debug.keystore" -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" 2>/dev/null
cat > "$CFG/editor_settings-${VER%.stable}.tres" <<TRES
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$CFG/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
export/android/shutdown_adb_on_exit = true
TRES
"$GODOT_HOME/godot" --version
