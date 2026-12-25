#!/bin/bash
# Plays through menus and floors with real key and mouse events, no window.  Usage: tests/inputs.sh [training mistakes skip config endless story fits lazy1 ... floor5]
GD="${GODOT:-/d/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
[ $# = 0 ] && set -- training mistakes skip config endless story fits lazy1 lazy2 lazy3 lazy4 lazy5 floor1 floor2 floor3 floor4 floor5
T=$(mktemp -d)
printf '%s\n' "$@" | xargs -P ${JOBS:-4} -I{} sh -c 'timeout 108 "$1" --headless --audio-driver Dummy --path . res://tests/input.tscn -- test input {} > "$2/{}.log" 2>&1' _ "$GD" "$T"
for i in "$@"; do echo "== $i"; grep -E "INPUT|  ok|FAIL|SCRIPT ERROR|Parse Error|at: .*res://" "$T/$i.log" | awk '!seen[$0]++' | cut -c1-260 | head -40; done
