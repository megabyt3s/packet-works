#!/bin/bash
# DO IT FOR ME on floors that were left in a mess, in parallel and without a window.  Usage: FIRST=1 tests/doits.sh [messes per floor] [floors...]
GD="${GODOT:-/d/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
N=${1:-9}; shift; [ $# = 0 ] && set -- 1 2 3 4 5 6 9
T=$(mktemp -d)
printf '%s\n' "$@" | xargs -P 5 -I{} sh -c 'timeout 60 "$1" --headless --audio-driver Dummy --path . res://tests/doit.tscn -- test doit {} "$4" "$3" > "$2/{}.log" 2>&1' _ "$GD" "$T" "$N" "${FIRST:-1}"
for i in "$@"; do grep -E "DOIT|FAIL|SCRIPT ERROR|Parse Error|at: .*res://" "$T/$i.log" | awk '!s[$0]++' | cut -c1-330 | head -${LINES_MAX:-9}; done
