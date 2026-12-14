#!/usr/bin/env bash
# Toggle the upstream Quickshell wallpaper picker.
set -u
dir="$HOME/.config/quickshell/modules/wallpapers"
if qs ipc -p "$dir" call wallpapers close >/dev/null 2>&1; then exit 0; fi
exec qs -n -p "$dir"
