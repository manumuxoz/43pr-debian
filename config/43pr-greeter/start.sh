#!/bin/sh
# Start the Quickshell greeter inside the minimal Hyprland greeter compositor.
# If it cannot run (or the user chooses the classic login), fall back to
# hyprlogin, which is still installed and configured.
set -u

QS=/usr/bin/qs
MARKER=/var/lib/greetd/session-started

rm -f "$MARKER" 2>/dev/null || true

if [ -x "$QS" ] && [ -f /etc/43pr-greeter/shell.qml ]; then
    "$QS" -p /etc/43pr-greeter/shell.qml
    rc=$?
    if [ -f "$MARKER" ]; then
        # greetd has started the user session; this process may be killed any moment.
        exit 0
    fi
    echo "43pr-greeter: qs exited with $rc; falling back to hyprlogin" >&2
fi

exec /usr/bin/hyprlogin
