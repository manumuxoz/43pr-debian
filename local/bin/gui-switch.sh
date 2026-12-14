#!/usr/bin/env bash
# Switch between the new Quickshell shell and the legacy flat-QML shell.
# Usage: gui-switch.sh new|legacy|status
set -u
case "${1:-status}" in
  new)
    "$HOME/.local/bin/qs-cleanup.sh" 2>/dev/null || true
    pkill -x waybar 2>/dev/null || true
    pkill -f 'waybar-ipc-shim.py' 2>/dev/null || true
    pkill -x qs 2>/dev/null || true
    sleep 0.6
    setsid -f env QS_ICON_THEME=Papirus QSG_RENDER_LOOP=basic qs >/tmp/qs-new.log 2>&1
    sleep 1
    pgrep -x qs >/dev/null && echo "new Quickshell shell started" || { echo "new shell failed"; tail -20 /tmp/qs-new.log; exit 1; }
    ;;
  legacy)
    "$HOME/.local/bin/qs-cleanup.sh" 2>/dev/null || true
    pkill -x qs 2>/dev/null || true
    sleep 0.6
    setsid -f env QSG_RENDER_LOOP=basic qs -p "$HOME/.config/quickshell/shell-legacy.qml" >/tmp/qs-legacy.log 2>&1
    setsid -f "$HOME/.config/hypr/scripts/waybar-start.sh" >/dev/null 2>&1 || true
    sleep 1
    pgrep -x qs >/dev/null && echo "legacy Quickshell shell + Waybar started" || { echo "legacy shell failed"; tail -20 /tmp/qs-legacy.log; exit 1; }
    ;;
  status)
    echo "Quickshell:"; qs list 2>&1 | sed -n '1,12p'
    echo "Waybar:"; pgrep -a -x waybar || echo "not running"
    ;;
  *) echo "usage: gui-switch.sh new|legacy|status" >&2; exit 2 ;;
esac
