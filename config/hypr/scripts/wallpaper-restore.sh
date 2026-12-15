#!/usr/bin/env bash
# Restore the wallpaper recorded by theme.py.
set -u
state="${XDG_STATE_HOME:-$HOME/.local/state}/43pr/state.json"
img="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("wallpaper",""))' "$state" 2>/dev/null || true)"
[[ -n "$img" && -f "$img" ]] || exit 0

if command -v awww >/dev/null 2>&1 && command -v awww-daemon >/dev/null 2>&1; then
    pkill -x swaybg 2>/dev/null || true
    pkill -x hyprpaper 2>/dev/null || true
    # A stale live wallpaper would cover the restored static image.
    case "${img,,}" in
        *.mp4|*.mkv|*.webm|*.mov) ;;
        *) pkill -CONT -x mpvpaper 2>/dev/null || true
           pkill -x mpvpaper 2>/dev/null || true
           rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/43pr/last-live" ;;
    esac
    for _ in {1..20}; do awww query >/dev/null 2>&1 && break; sleep 0.25; done
    # Lienzo con los márgenes de Hyprland; `fill` es el respaldo full-bleed.
    fit="$HOME/.config/43pr/bin/wallpaper-fit.py"
    if [[ -f "$fit" ]] && python3 "$fit" "$img" fill >/dev/null 2>&1; then
        exit 0
    fi
    awww img "$img" -t none 2>/dev/null && exit 0
fi

# Debian shim / swaybg fallback.
pkill -x swaybg 2>/dev/null || true
sleep 0.2
setsid -f swaybg -i "$img" -m stretch >/dev/null 2>&1 || \
    "$HOME/.local/bin/awww" img "$img" || true
