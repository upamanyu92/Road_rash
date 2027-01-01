#!/usr/bin/env bash
# Runs the game's tests:  tools/test.sh [all|quick]
# "quick" needs no display. "all" also plays the real app under a virtual one, which takes a Vulkan driver (lavapipe will do)
# and xvfb-run. GODOT names the editor binary (default: ~/godot/godot, then godot on the PATH).
set -uo pipefail
cd "$(dirname "$0")/../game"
GODOT="${GODOT:-$([ -x "$HOME/godot/godot" ] && echo "$HOME/godot/godot" || command -v godot)}"
bad=0
run() {                                   # run <seconds> <test> [args...]
  local t="$1" name="$2"; shift 2
  echo "== $name"
  timeout "$t" "$GODOT" --headless --path . -s "res://tests/$name.gd" -- "$@" 2>&1 | grep -vE "^$|^Godot Engine|ObjectDB|core/object" | tee /tmp/rr-test.log
  local rc=${PIPESTATUS[0]}
  if [ "$rc" != 0 ] || grep -qE "^FAIL|SCRIPT ERROR|Parse Error" /tmp/rr-test.log; then echo "** $name failed ($rc)"; bad=1; fi
}
"$GODOT" --headless --path . --import > /tmp/rr-import.log 2>&1 || { cat /tmp/rr-import.log; exit 1; }
run 120 check_scripts
run 300 parity_world
run 600 parity_race
run 120 chain_test
run 120 net_test
run 30 quality_test
run 30 save_test
run 60 migrate_test "res://tests/ref/save-1x/log=4200" "res://tests/ref/save-1x/tables=4204"
if [ "${1:-all}" = all ]; then
  echo "== flow_test"
  timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --audio-driver Dummy --resolution 800x360 -s res://tests/flow_test.gd -- fresh=1 quality=low touch=1 dpi=1 2>&1 | grep -vE "^$|^Godot Engine|ObjectDB|core/object|^RIOTBENCH" | tee /tmp/rr-test.log
  grep -q "^0 problems" /tmp/rr-test.log && ! grep -qE "SCRIPT ERROR|SHADER ERROR" /tmp/rr-test.log || { echo "** flow_test failed"; bad=1; }
fi
[ $bad = 0 ] && echo "All tests passed."
exit $bad
