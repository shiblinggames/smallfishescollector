#!/bin/bash
# Before a commit: every *_check.gd, the two smokes, the two-copy Charter
# smoke and parity. Expect "test files with problems: 0", "0 failed, 0
# errors" three times and "parity ok".
#   tools/checks.sh
G="${GODOT:-/c/Users/Kong/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
P="$(cd "$(dirname "$0")/.." && pwd)"
cd "$P"
H=$(mktemp); C=$(mktemp); L=$(mktemp)
# Six at a time: each keeps its saves in a folder of its own, but the two
# smokes share one, so they go one after the other.
one() {
  for f in "$@"; do
    out=$(timeout 600 "$G" --headless --path "$P" -s "$f" 2>&1)
    n=$(echo "$out" | grep -c "SCRIPT ERROR")
    # ok as a word: the "ok" in "smoke" once passed a failing smoke.
    last=$(echo "$out" | grep -wE "ok|FAILED" | tail -1)
    if [ "$n" != "0" ] || echo "$out" | grep -q FAILED || [ -z "$last" ]; then echo "PROBLEM $(basename $f .gd) | $last | script_errors=$n"; echo "$out" | grep -E "FAILED|SCRIPT ERROR" | head -5 | sed "s/^/    /"; fi
  done
}
B=$(mktemp); R=$(mktemp)
# Parity first rewrites content/rules.json and imports the project; a test
# file that started in that moment read them half written (2026-12-28). So the
# others wait for that, then run beside the rest of it.
W=$(mktemp)
( cd "$P/.." && PARITY_READY="$(cygpath -m "$W" 2>/dev/null || echo "$W")" node game/tools/parity.mjs 2>&1 | grep -E "parity ok|FAIL" | tail -5 > "$R" ) &
PP=$!
while [ ! -s "$W" ] && kill -0 $PP 2>/dev/null; do sleep 1; done
one tests/smoke_fishing.gd tests/smoke_docking.gd >> "$B" &
for f in tests/*_check.gd; do
  # import_check needs IMPORT_DIR (a folder of converted web captains).
  [ "$(basename $f)" = import_check.gd ] && [ -z "$IMPORT_DIR" ] && continue
  while [ "$(jobs -rp | wc -l)" -ge 7 ]; do wait -n; done
  one "$f" >> "$B" &
done
wait
cat "$B"
bad=$(grep -c "^PROBLEM" "$B")
echo "test files with problems: $bad"
# The crew's great fish, two games over the line (its own port, beside the Charter's run).
HH=$(mktemp); HC=$(mktemp)
timeout 120 "$G" --headless --path "$P" -s tests/smoke_hunt.gd -- --role=host --as=anna --charter-port=24672 > "$HH" 2>&1 &
timeout 120 "$G" --headless --path "$P" -s tests/smoke_hunt.gd -- --role=crew --as=ben --charter-port=24672 > "$HC" 2>&1 &
timeout 300 "$G" --headless --path "$P" -s tests/smoke_charter.gd -- --role=host --as=anna --charter-port=24671 > "$H" 2>&1 &
sleep 3
timeout 300 "$G" --headless --path "$P" -s tests/smoke_charter.gd -- --role=late --as=cal --charter-port=24671 > "$L" 2>&1 &
timeout 300 "$G" --headless --path "$P" -s tests/smoke_charter.gd -- --role=crew --as=ben --charter-port=24671 > "$C" 2>&1
wait
echo "hunt: $(cat "$HH" "$HC" | grep -c "hunt smoke: ok") of 2 ok, $(cat "$HH" "$HC" | grep -c 'SCRIPT ERROR') errors"
echo "host: $(grep -c FAILED "$H") failed, $(grep -c 'SCRIPT ERROR' "$H") errors; crew: $(grep -c FAILED "$C") failed, $(grep -c 'SCRIPT ERROR' "$C") errors; late: $(grep -c FAILED "$L") failed, $(grep -c 'SCRIPT ERROR' "$L") errors"
cat "$R"
