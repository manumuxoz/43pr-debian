#!/usr/bin/env sh
# Kill long-lived helper processes left behind by a previous Quickshell instance.
# Quickshell's Process children are not always reaped when the shell restarts
# (notably playerctl --follow); without this, every restart leaks ~6 MiB.
pkill -f 'playerctl --all-players --follow' 2>/dev/null || true
