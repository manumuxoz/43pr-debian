# Screenshots

Captures of this setup, linked from the main READMEs. The active desktop is the
upstream Quickshell shell; the captures that show Waybar or wofi are from the
legacy fallback, not the active shell. No new screenshots have been captured.

- `waybar.jpg` — legacy shell with the Waybar bar (also usable as the GitHub social preview)
- `wofi.jpg` — legacy wofi launcher
- `quickshell.jpg` — Quickshell settings window (`SUPER+I`); the active shell now uses the upstream Settings panel
- `wallpapers.jpg` — `SUPER+W` wallpaper picker (hyprquickpaper)
- `escritorios.jpg` — legacy wofi workspace switcher
- `fastfetch-kitty.jpg` — fastfetch in kitty
- `notas.jpg` — historical capture of the removed legacy notepad; not linked from the READMEs

How to capture on Hyprland (grim is enough):

```bash
# whole primary monitor
grim -o eDP-1 desktop.png
# or an interactive region
grim -g "$(slurp)" shot.png
# a video (SUPER+R recorder OSD; gpu-screen-recorder in the active shell,
# wf-recorder in the legacy fallback)
~/.local/bin/record-toggle.sh
```

Compress and convert with ImageMagick, then add the images to `README.md` and
`README.es.md` in a `## Screenshots` section (and use one as the GitHub social
preview in Settings → General → Social preview):

```bash
magick desktop.png -resize 1920x -strip -quality 82 desktop.jpg
```

Close anything private before capturing.
