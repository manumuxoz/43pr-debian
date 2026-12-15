#!/bin/sh
# greetd entry point: start the greeter compositor with our own Hyprland config.
export HYPRLAND_CONFIG=/etc/43pr-greeter/hyprland-greeter.lua
exec /usr/bin/start-hyprland
