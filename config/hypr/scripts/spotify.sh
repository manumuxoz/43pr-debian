#!/usr/bin/env bash
# ~/.config/hypr/scripts/spotify.sh
# Lanza Spotify o enfoca su ventana si ya esta abierto.
#
# Spotify es Electron bajo Xwayland. Con xwayland:force_zero_scaling la UI se
# renderiza a 1x y en eDP-1 (escala 1.75) sale diminuta; de ahi el factor de
# escala fijo. Cerrar la ventana la manda a la bandeja (libayatana-appindicator)
# y Waybar no tiene bandeja, asi que el atajo debe poder recuperarla.

set -u

SCALE=1.75

# Con argumentos (%U del .desktop, enlaces spotify:) se delega siempre en el
# cliente; la instancia unica existente se encarga de abrir el enlace.
if [ "$#" -eq 0 ] && hyprctl clients -j 2>/dev/null \
        | jq -e 'any(.[]; .class == "Spotify")' >/dev/null 2>&1; then
    hyprctl dispatch 'hl.dsp.focus({ window = "class:^Spotify$" })' >/dev/null
    exit 0
fi

exec spotify --force-device-scale-factor="$SCALE" "$@"
