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
# La cola de Spotify se lee por el puerto de depuracion de Electron. Sin el
# flag, spotify-queue.py no puede conectar y la cola del OSD queda vacia.
CDP_PORT="${SPOTIFY_CDP_PORT:-9222}"
CDP_URL="http://127.0.0.1:${CDP_PORT}/json/version"

cdp_ok() { curl -fsS --max-time 0.4 "$CDP_URL" >/dev/null 2>&1; }

# Con argumentos (%U del .desktop, enlaces spotify:) se delega siempre en el
# cliente; la instancia unica existente se encarga de abrir el enlace.
if [ "$#" -eq 0 ] && hyprctl clients -j 2>/dev/null \
        | jq -e 'any(.[]; .class == "Spotify")' >/dev/null 2>&1; then
    if cdp_ok; then
        hyprctl dispatch 'hl.dsp.focus({ window = "class:^Spotify$" })' >/dev/null
        exit 0
    fi
    # Hay una instancia antigua sin puerto de depuracion. Se reinicia una vez
    # para que la cola funcione; Spotify restaura la reproduccion al arrancar.
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a Spotify "Reiniciando Spotify" \
            "Se activa el puerto de depuracion para sincronizar la cola." >/dev/null 2>&1 || true
    fi
    pkill -x spotify >/dev/null 2>&1 || true
    sleep 1
fi

exec spotify --force-device-scale-factor="$SCALE" --remote-debugging-port="$CDP_PORT" "$@"
