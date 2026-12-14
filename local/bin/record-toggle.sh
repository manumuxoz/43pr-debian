#!/usr/bin/env bash
# Toggle screen recording: gpu-screen-recorder when available (new shell OSD),
# otherwise the Debian wf-recorder wrapper.
set -u
GSR="$(command -v gpu-screen-recorder 2>/dev/null || true)"
PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/gsr.pid"

if [ -z "$GSR" ]; then
    exec "$HOME/.local/bin/screen-record.sh"
fi

if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    kill -INT "$(cat "$PIDFILE")"
    rm -f "$PIDFILE"
    exit 0
fi

DIR="$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Vídeos")/Grabaciones de la pantalla"
mkdir -p "$DIR"
MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' 2>/dev/null | head -n1)"
[ -n "$MON" ] || MON="screen"
FILE="$DIR/rec-$(date +%F_%H-%M-%S).mp4"
"$GSR" -w "$MON" -f 60 -a default_output -o "$FILE" >/tmp/gsr.log 2>&1 &
PID=$!
echo "$PID" > "$PIDFILE"
sleep 0.6
if kill -0 "$PID" 2>/dev/null; then
    notify-send "Grabación" "Grabando ($MON) → $FILE (SUPER+R para parar)"
else
    rm -f "$PIDFILE"
    notify-send "Grabación" "gpu-screen-recorder no pudo arrancar (ver /tmp/gsr.log); usando wf-recorder"
    exec "$HOME/.local/bin/screen-record.sh"
fi
