#!/usr/bin/env bash
# emulator.sh <system image>: creates and boots a headless emulator on a Linux machine with KVM, for smoke.sh.
# Gives up with the emulator's own log when it does not come up.
set -uo pipefail
IMAGE="$1"
SDK="$ANDROID_HOME/cmdline-tools/latest/bin"; ADB="$ANDROID_HOME/platform-tools/adb"
LOG="${LOG:-emulator.log}"
export ANDROID_AVD_HOME="${ANDROID_AVD_HOME:-$HOME/.android/avd}"; mkdir -p "$ANDROID_AVD_HOME"      # else the two tools look in different places
if [ -e /dev/kvm ] && [ ! -w /dev/kvm ]; then sudo chmod 666 /dev/kvm; fi
ls -l /dev/kvm; df -h / | tail -1; free -g | sed -n 2p
for try in 1 2 3 4; do                                   # the download sometimes arrives broken
  yes 2> /dev/null | "$SDK/sdkmanager" emulator platform-tools "$IMAGE" 2>&1 | grep -iE "error|warning"
  [ -f "$ANDROID_HOME/${IMAGE//;//}/system.img" ] && break
  echo "- no system image yet, trying again"; rm -rf "$ANDROID_HOME/${IMAGE//;//}"; sleep $((try * 10))
done
echo no | "$SDK/avdmanager" create avd -n riot -k "$IMAGE" -d pixel_6 --force || exit 1
"$ANDROID_HOME/emulator/emulator" -version | head -2
"$ANDROID_HOME/emulator/emulator" -accel-check
nohup "$ANDROID_HOME/emulator/emulator" -avd riot -no-window -no-audio -no-boot-anim -no-snapshot -no-metrics -gpu "${GPU:-swiftshader_indirect}" \
  -cores 4 -memory 4096 -partition-size 6144 -skin 1280x576 > "$LOG" 2>&1 &
PID=$!
end=$((SECONDS + 600))
until [ "$("$ADB" shell getprop sys.boot_completed 2> /dev/null | tr -d '\r')" = 1 ]; do
  kill -0 $PID 2> /dev/null || { echo "::error::the emulator quit"; cat "$LOG"; exit 1; }
  [ $SECONDS -lt $end ] || { echo "::error::the emulator did not boot in ten minutes"; tail -60 "$LOG"; "$ADB" devices; exit 1; }
  sleep 4
done
echo "booted in $((SECONDS)) s"
"$ADB" shell wm density 213
"$ADB" shell input keyevent 82
"$ADB" shell settings put global window_animation_scale 0
"$ADB" shell settings put global hide_error_dialogs 1
sleep 45                                                  # let it finish starting up before anything is timed
