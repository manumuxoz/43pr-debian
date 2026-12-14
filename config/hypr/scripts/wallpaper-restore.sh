#!/usr/bin/env bash
# Restore the wallpaper recorded by theme.py.
set -u
state="${XDG_STATE_HOME:-$HOME/.local/state}/43pr/state.json"
img="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("wallpaper",""))' "$state" 2>/dev/null || true)"
[[ -n "$img" && -f "$img" ]] || exit 0

if command -v awww >/dev/null 2>&1 && command -v awww-daemon >/dev/null 2>&1; then
    pkill -x swaybg 2>/dev/null || true
    pkill -x hyprpaper 2>/dev/null || true
    for _ in {1..20}; do awww query >/dev/null 2>&1 && break; sleep 0.25; done
    awww img "$img" -t none 2>/dev/null && exit 0
fi

# Debian shim / swaybg fallback.
pkill -x swaybg 2>/dev/null || true
sleep 0.2
setsid -f swaybg -i "$img" -m stretch >/dev/null 2>&1 || \
    "$HOME/.local/bin/awww" img "$img" || true
