#!/bin/bash
# Runs the network tests in six independent parts at the same time.
GD="${GODOT:-/d/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); pids=()
run() { timeout 55 "$GD" --headless --path . --script res://tests/test_net.gd -- "$@" > "$T/$1$2.log" 2>&1; echo "exit $?" >> "$T/$1$2.log"; }
run rules & pids+=($!)
run help & pids+=($!)
for i in 0 1 2 3; do run endless $i 4 & pids+=($!); done
wait "${pids[@]}"
grep -hE "FAIL|NET TESTS|SCRIPT ERROR|Parse Error|at: GDS|exit [^0]" "$T"/*.log | sort | uniq -c | sort -rn | head -${1:-30}
