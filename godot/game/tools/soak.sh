#!/bin/bash
# The soak (tests/soak.gd): plays round and round on a scratch captain and
# fails if anything keeps growing, or on any SCRIPT ERROR. Minutes long, so
# it is not part of checks.sh: run it before a playtest build, and after
# work on screens, fights or Charters.
#   tools/soak.sh                       the usual run
#   tools/soak.sh --rounds=30           a long one
#   tools/soak.sh --only=fight          one chore: sail fish rooms menus fight dive charter
#   tools/soak.sh --plant               leaks on purpose: must FAIL
#   WINDOW=1 tools/soak.sh              in a (silent) window: judges memory and textures too
G="${GODOT:-/c/Users/Kong/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
P="$(cd "$(dirname "$0")/.." && pwd)"
LOG=$(mktemp)
if [ -n "$WINDOW" ]; then HOW="--disable-vsync --audio-driver Dummy"; else HOW="--headless"; fi
"$G" $HOW --fixed-fps 30 --path "$P" -s tests/soak.gd -- "$@" 2>&1 | tee "$LOG" | grep --line-buffered -E "^  |^$|SCRIPT ERROR|^   at: "
code=${PIPESTATUS[0]}
n=$(grep -c "SCRIPT ERROR" "$LOG")
echo "script errors: $n (log: $LOG)"
[ "$code" = "0" ] && [ "$n" = "0" ] && grep -q "soak: ok" "$LOG"
