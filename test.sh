#!/usr/bin/env bash
# Check the X11 backend on a private TigerVNC X server. Needs Xvnc and xinput.
set -euo pipefail
trap 'echo "FAIL line $LINENO" >&2' ERR
cd "$(dirname "$0")"
unset XDG_CURRENT_DESKTOP WAYLAND_DISPLAY SWAYSOCK HYPRLAND_INSTANCE_SIGNATURE

dispfile=$(mktemp)
Xvnc -displayfd 3 -SecurityTypes None -rfbport -1 -nolisten tcp 3>"$dispfile" 2>/dev/null &
xvnc=$!
trap 'rm -f "$dispfile"; kill "$xvnc"' EXIT
for _ in {1..50}; do [[ -s $dispfile ]] && break; sleep 0.1; done
DISPLAY=:$(<"$dispfile")
export DISPLAY

map() { xinput get-button-map 'TigerVNC pointer'; }

[[ $(./ambidex right) == right && $(map) == '1 2 3 '* ]]
[[ $(./ambidex toggle) == left && $(map) == '3 2 1 '* ]]
[[ $(./ambidex status) == left ]]
[[ $(./ambidex toggle) == right && $(map) == '1 2 3 '* ]]
./ambidex left >/dev/null; today=$(./ambidex daily)
./ambidex right >/dev/null; [[ $(./ambidex daily) == "$today" ]]
echo ok
