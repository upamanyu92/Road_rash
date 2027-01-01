#!/usr/bin/env bash
# smoke.sh <new.apk> [old.apk]: drives the app on the connected emulator or phone the way a player would, and checks that it copes.
# With an old 1.x APK it first plays with that one, then installs the new one over it: the update a real player gets.
# Screenshots and the log end up in $OUT (build/smoke).
set -uo pipefail
NEW="$1"; OLD="${2:-}"
PKG=io.github.upamanyu92.redlineriot
OUT="${OUT:-build/smoke}"; mkdir -p "$OUT"
bad=0
ok() { echo "ok    $1"; }
no() { echo "FAIL  $1"; [ -z "${GITHUB_ACTIONS:-}" ] || echo "::error::$1"; bad=1; }
is() { if "${@:2}"; then ok "$1"; else no "$1"; fi; }
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
alive() { [ -n "$(adb shell pidof $PKG)" ]; }
front() { adb shell dumpsys activity activities | grep -E "(top|m)ResumedActivity" | grep -q "$PKG"; }
said() { adb logcat -d -s godot:V | grep -F "RIOT $1" | wc -l; }                    # how often the game has logged this
wait_for() {                                                                          # wait_for <seconds> <text> [times]
  local end=$((SECONDS + $1))
  while [ "$(said "$2")" -lt "${3:-1}" ]; do [ $SECONDS -lt $end ] && alive || return 1; sleep 2; done
}
node() {                                                                              # centre of a UI node by its text
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb exec-out cat /sdcard/ui.xml 2> /dev/null |
    grep -oiE "text=\"$1[^\"]*\"[^>]*bounds=\"[^\"]*\"" | head -1 | grep -oE "[0-9]+" | tail -4 | xargs | awk 'NF==4 {print int(($1+$3)/2), int(($2+$4)/2)}'
}
start() { adb shell am start -W -n "$PKG/$PKG.MainActivity" | grep -E "Status|TotalTime|Error" | xargs echo "     "; }

echo "Device: $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')), $(adb shell getprop ro.product.cpu.abilist | tr -d '\r'), page size $(adb shell getconf PAGE_SIZE | tr -d '\r'), $(adb shell wm size | tr -d '\r')"
adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 0
adb shell settings put secure immersive_mode_confirmations confirmed      # no "viewing full screen" panel in the way
adb shell settings put global hide_error_dialogs 1                        # nor "launcher isn't responding", when the machine is slow
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null 2>&1
adb uninstall $PKG > /dev/null 2>&1; adb logcat -c

if [ -n "$OLD" ]; then
  is "1.x installs" adb install "$OLD"
  start
  at=""; for _ in $(seq 24); do at="$(node "Sound: ?on")"; [ -n "$at" ] && break; sleep 5; done
  shot 1-old
  [ -n "$at" ] || at="${OLD_SOUND_AT:-376 526}"                                       # no help from the page: where the button is on the CI screen
  adb shell input tap $at
  off=""; for _ in $(seq 12); do sleep 5; off="$(node "Sound: ?off")"; [ -n "$off" ] && break; done
  shot 1-old-tapped
  if [ -n "$off" ]; then ok "turned the sound off in 1.x"; else no "could not turn the sound off in 1.x"; fi
  sleep 10; adb shell input keyevent HOME; sleep 10                                   # the browser writes its storage a little later
  adb shell am force-stop $PKG
  if adb root 2>&1 | grep -qE "restarting|already"; then                              # emulators only: keep what it wrote
    adb wait-for-device; sleep 2
    adb pull "/data/data/$PKG/app_webview/Default/Local Storage/leveldb" "$OUT/leveldb" > /dev/null 2>&1; ls -l "$OUT/leveldb" 2> /dev/null | awk 'NR>1 {print "      " $5, $9}'
    adb unroot > /dev/null 2>&1; sleep 2; adb wait-for-device
  fi
fi

is "the new version installs${OLD:+ over it}" adb install -r "$NEW"
start
is "reaches the garage" wait_for 300 "ready"
adb logcat -d -s godot:V | grep -F "RIOT " | sed 's/^.*RIOT/      RIOT/'
case "$NEW" in *-test*) is "a test build has everything open" [ "$(said "test build: 24 levels, 5 bikes, 4 weapons open")" -ge 1 ];; esac
sleep 20; shot 2-garage                                                               # past the end of the first music loop
is "still running after 20 seconds in the garage" alive
if [ -n "$OLD" ]; then is "the 1.x save came along, with its setting" [ "$(said "took over a 1.x save: 0 levels cleared, \$0, sound off")" = 1 ]; fi

read -r W H < <(adb exec-out screencap -p | python3 -c 'import sys,struct; b=sys.stdin.buffer.read(24); print(*struct.unpack(">II", b[16:24]))')
D=$(adb shell wm density | grep -oE "[0-9]+" | tail -1)
dp() { echo $(($1 * D / 160)); }
if [ "$W" -gt "$H" ]; then X=$((W - $(dp 130))); Y=$((H - $(dp 36))); else X=$((W / 2)); Y=$((H - $(dp 86))); fi
adb shell input tap $X $Y
is "a tap on START RACE starts the race" wait_for 60 "race"
for i in 1 2 3; do sleep 15; shot 3-race-$i; done
is "still running" alive
adb shell input keyevent BACK
is "back pauses it" wait_for 20 "paused"
sleep 2; shot 4-paused
adb shell input keyevent HOME; sleep 5
is "survives going to the background" alive
start; sleep 5
is "and comes back to the front" front
shot 5-back
adb shell input keyevent BACK
is "back again returns to the garage" wait_for 150 "garage" 2           # AUTO may take a tier off here and load again
sleep 2; shot 6-garage
adb shell input keyevent BACK; sleep 4
if front; then no "back in the garage leaves the app"; else ok "back in the garage leaves the app"; fi
start; sleep 3
is "and it comes straight back" front
[ "$(said ready)" = 1 ] && ok "without starting over" || no "it started over"
adb shell am force-stop $PKG; sleep 2; start
is "starts again after being closed" wait_for 120 "ready" 2
adb logcat -d -s godot:V | grep -F "RIOT ready" | tail -1 | sed 's/^.*RIOT/      RIOT/'
if [ -n "$OLD" ]; then is "without taking the old save over a second time" [ "$(said "took over")" = 1 ]; fi

adb logcat -d > "$OUT/logcat.txt"
if grep -E "FATAL EXCEPTION|SCRIPT ERROR|SHADER ERROR|Fatal signal|ANR in $PKG" "$OUT/logcat.txt" | head -5 | grep .; then no "errors in the log"; else ok "no crashes, script errors or shader errors in the log"; fi
exit $bad
