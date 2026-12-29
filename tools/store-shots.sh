#!/usr/bin/env bash
# Renders the Play Store screenshots from the game itself, on Ultra:  tools/store-shots.sh [out dir] [name filter]
# Same seeds, same pictures. Needs a display and a Vulkan driver (xvfb-run and lavapipe will do, at a minute or two each).
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:-store/screenshots}")"; ONLY="${2:-}"; mkdir -p "$OUT"
GODOT="${GODOT:-$([ -x "$HOME/godot/godot" ] && echo "$HOME/godot/godot" || command -v godot)}"
RUN=(); [ -n "${DISPLAY:-}" ] || RUN=(xvfb-run -a -s "-screen 0 3200x1600x24")
snap() {                          # snap <name> <size> <dp scale> <game arguments...>
  local name="$1" size="$2" dpi="$3"; shift 3
  [[ "$name" == *"$ONLY"* ]] || return 0
  "${RUN[@]}" "$GODOT" --path game --audio-driver Dummy --resolution "$size" -- fresh=1 quality=ultra touch=1 dpi="$dpi" "$@" "shot=$OUT/$name.jpg@${AT:-0.12}" 2>&1 | grep -E "ERROR|draws"
}
coast=(level=1 race=1 seed=11 ff=10 bike=1 weapon=chain attack=punch)
night=(level=4 race=1 seed=13 ff=11 bike=1 weapon=chain attack=punch)
sunset=(level=17 race=1 seed=16 ff=14.5 bike=1 weapon=chain attack=punch)
storm=(level=11 race=1 seed=18 ff=14 bike=1 weapon=bat attack=punch)
garage=(level=1 rich=1 bike=2)
P=(1920x1080 2.35); S=(1920x1200 1.9); L=(2560x1600 2.1)
snap phone-1-race-coast "${P[@]}" "${coast[@]}"
snap phone-2-race-night "${P[@]}" "${night[@]}"
snap phone-3-race-sunset "${P[@]}" "${sunset[@]}"
snap phone-4-race-storm "${P[@]}" "${storm[@]}"
AT=0.8 snap phone-5-garage "${P[@]}" "${garage[@]}"
AT=0.8 snap phone-6-multiplayer "${P[@]}" "${garage[@]}" open=party
AT=4 snap phone-7-results "${P[@]}" quality=medium level=1 rich=1 race=1 seed=8 ff=200 bike=4 weapon=chain open=wait
snap tablet7-1-race-coast "${S[@]}" "${coast[@]}"
snap tablet7-2-race-night "${S[@]}" "${night[@]}"
AT=0.8 snap tablet7-3-garage "${S[@]}" "${garage[@]}"
snap tablet10-1-race-sunset "${L[@]}" "${sunset[@]}"
snap tablet10-2-race-storm "${L[@]}" "${storm[@]}"
AT=0.8 snap tablet10-3-multiplayer "${L[@]}" "${garage[@]}" open=party
# wide and without the HUD; make-feature.mjs crops it so that the riders end up right of the title
[ -z "$ONLY" ] || snap feature-bg 3200x1000 2 "${night[@]}" hud=0
