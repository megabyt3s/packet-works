#!/bin/bash
# Screenshots of all screens and of one floor.  Usage: tests/shots.sh <folder> [screens...] [floor numbers...]
GD="${GODOT:-/d/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/.." || exit 1
OUT="$1"; shift; mkdir -p "$OUT"
printf '%s\n' "$@" | xargs -P 3 -I{} sh -c 'case {} in [0-9]*) k=bot;; *) k=screens;; esac; timeout 58 "$1" --path . --audio-driver Dummy res://tests/$k.tscn -- test $k {} "$2" 2>&1 | grep -E "BOT|SCRIPT ERROR|at: .*res://" | sort | uniq -c | head -12' _ "$GD" "$OUT"
