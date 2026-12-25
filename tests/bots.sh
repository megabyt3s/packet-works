#!/bin/bash
# Plays the given floors with the bot, four at a time and without a window.  Usage: tests/bots.sh 0 1 2 3
GD="${GODOT:-/d/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d)
printf '%s\n' "$@" | xargs -P 4 -I{} sh -c 'timeout 58 "$1" --headless --audio-driver Dummy --path . res://tests/bot.tscn -- test bot {} > "$2/{}.log" 2>&1; echo "exit $?" >> "$2/{}.log"' _ "$GD" "$T"
for i in "$@"; do grep -E "BOT|hint:|SCRIPT ERROR|Parse Error|at: .*res://|exit [^0]" "$T/$i.log" | sort | uniq -c | sort -rn | head -14; done
