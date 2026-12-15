#!/usr/bin/env bash
# Usage: commands.sh <wallpaper-file> [ignored] [ignored] [notheme] [resize]
# Wallpaper changes are intentionally instant: awww is always called with `-t none`.
# The old transition/duration arguments are still accepted so existing callers keep working.

img="$1"
resize="${5:-fill}"

# picker label -> awww --resize value (and mpv scaling for live wallpapers)
case "$resize" in
    fit)     awww_resize=fit;     mpv_scale="--panscan=0.0" ;;
    stretch) awww_resize=stretch; mpv_scale="--keepaspect=no" ;;
    center)  awww_resize=no;      mpv_scale="--video-unscaled=yes" ;;
    *)       awww_resize=crop;    mpv_scale="--panscan=1.0" ;;
esac

fit="$HOME/.config/43pr/bin/wallpaper-fit.py"

# Compone la imagen en un lienzo con los márgenes de Hyprland (general:gaps_out)
# y lo aplica por salida. Si el helper no está o falla, full-bleed de antes.
apply_still() {
    local image="$1"
    if [[ -f "$fit" ]] && command -v python3 >/dev/null 2>&1 \
            && python3 "$fit" "$image" "$resize"; then
        return 0
    fi
    awww img "$image" --resize "$awww_resize" -t none
}

[[ -f "$img" ]] || { echo "commands.sh: not a file: $img" >&2; exit 1; }
mkdir -p "$HOME/.cache/43pr"
echo "$img" > "$HOME/.cache/43pr/last-wallpaper"

mkdir -p "$HOME/.cache/43pr"
frames="$HOME/.cache/43pr/gif-frames"
theme_img="$img"

case "${img,,}" in
    *.mp4|*.mkv|*.webm|*.mov)
        # grab the first frame (used for theme.py)
        mkdir -p "$frames"
        theme_img="$frames/$(basename "$(dirname "$img")")-$(basename "${img%.*}").png"
        if [[ ! -f "$theme_img" ]]; then
            ffmpeg -nostdin -loglevel error -y -i "$img" -frames:v 1 "$theme_img" \
                2>>"$HOME/.cache/43pr/theme.log" || theme_img=""
        fi

        # stop the old live wallpaper, show the video's first frame, then start
        # mpvpaper on top of it.
        # On Debian mpvpaper is optional: without it, keep the extracted still.
        pkill -CONT -x mpvpaper 2>/dev/null || true; pkill -x mpvpaper 2>/dev/null || true
        if [[ -n "$theme_img" ]]; then
            apply_still "$theme_img"
        fi
        if command -v mpvpaper >/dev/null 2>&1; then
            setsid -f mpvpaper -o "no-audio loop hwdec=auto $mpv_scale" '*' "$img" \
                >>"$HOME/.cache/43pr/mpvpaper.log" 2>&1
            echo "$img" > "$HOME/.cache/43pr/last-live"
        else
            rm -f "$HOME/.cache/43pr/last-live"
        fi
        ;;
    *)
        # static/GIF wallpaper: stop any live wallpaper so it doesn't cover awww
        pkill -CONT -x mpvpaper; pkill -x mpvpaper
        rm -f "$HOME/.cache/43pr/last-live"

        # awww handles GIFs natively; los GIF animados se quedan full-bleed
        # porque el helper sólo compone imágenes estáticas. Evita además el
        # intento fallido de composición (y sus procesos) en cada GIF.
        case "${img,,}" in
            *.gif) awww img "$img" --resize "$awww_resize" -t none ;;
            *)     apply_still "$img" ;;
        esac

        # theme.py wants a still image, so use the first frame for animated formats
        case "${img,,}" in
            *.gif)
                mkdir -p "$frames"
                theme_img="$frames/$(basename "$(dirname "$img")")-$(basename "${img%.*}").png"
                if [[ ! -f "$theme_img" ]]; then
                    convert "${img}[0]" "$theme_img" 2>>"$HOME/.cache/43pr/theme.log" \
                        || theme_img="$img"   # fall back to the original on failure
                fi
                ;;
        esac
        ;;
esac

[[ -n "$theme_img" && -f "$theme_img" ]] || exit 0
[[ "$4" == "notheme" ]] && exit 0
# run theme.py, then make open GTK apps (Thunar etc.) reload the new colors
setsid -f bash -c '
    python3 "$HOME/.config/43pr/bin/theme.py" wallpaper "$1"
' _ "$theme_img" >>"$HOME/.cache/43pr/theme.log" 2>&1