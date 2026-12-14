#!/usr/bin/env bash
# 43pr-debian — installer for the Debian 13 (trixie) adaptation of the 43PR rice.
#
# Run as your regular user (never with sudo/root):
#     ./install.sh          # interactive
#     ./install.sh --yes    # non-interactive
#     ./install.sh --dry-run
#
# It only touches your HOME:
#   ~/.config/{43pr,dunst,gtk-3.0,gtk-4.0,hypr,kitty,matugen,quickshell,ranger,swappy,Thunar,waybar,wofi,xfce4}
#   ~/.local/bin/{awww,screen-record.sh,waybar}
#   ~/.local/share/fonts/43pr/
# Existing directories are backed up first under ~/.config-backups/43pr-debian-<date>/.
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIRS=(43pr dunst gtk-3.0 gtk-4.0 hypr kitty matugen quickshell ranger swappy Thunar waybar wofi xfce4)
STAMP="$(date +%Y-%m-%d_%H-%M-%S)"
BACKUP="$HOME/.config-backups/43pr-debian-$STAMP"

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }

usage() {
    cat <<'EOF'
Usage: ./install.sh [--yes|-y] [--dry-run] [--help|-h]

Copies the 43pr-debian configs into your HOME and runs theme.py apply.
Existing configs are backed up under ~/.config-backups/43pr-debian-<date>/.

  -y, --yes      do not ask for confirmation
  -n, --dry-run  show what would be done, change nothing
  -h, --help     show this help

Undo it later with ./uninstall.sh
EOF
}

ASSUME_YES=0
DRY_RUN=0
for arg in "$@"; do
    case "$arg" in
        -y|--yes)     ASSUME_YES=1 ;;
        -n|--dry-run) DRY_RUN=1 ;;
        -h|--help)    usage; exit 0 ;;
        *)            warn "Unknown option: $arg"; usage; exit 2 ;;
    esac
done

if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    warn "Do not run this script as root: it installs into your user's HOME."
    exit 1
fi

if ! command -v start-hyprland >/dev/null 2>&1; then
    warn "Hyprland (start-hyprland) was not found. Install the packages first,"
    warn "see packages.txt / README.md (trixie-backports)."
fi

cat <<EOF
This will install the 43pr-debian configuration into:
  ~/.config/{$(IFS=,; echo "${CONFIG_DIRS[*]}")}
  ~/.local/bin/{awww,screen-record.sh,waybar}
  ~/.local/share/fonts/43pr/

Existing files are backed up to: $BACKUP
EOF

if [[ $ASSUME_YES -eq 0 ]]; then
    read -r -p "Continue? [y/N] " answer
    [[ "$answer" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 0; }
fi

# --- backup -----------------------------------------------------------------
backed_up=0
if [[ $DRY_RUN -eq 1 ]]; then
    say "[dry-run] would back up existing configs to $BACKUP"
    for d in "${CONFIG_DIRS[@]}"; do
        if [[ -e "$HOME/.config/$d" ]]; then
            say "[dry-run]   backup ~/.config/$d"
            backed_up=1
        fi
    done
    [[ $backed_up -eq 1 ]] || say "[dry-run]   (no existing config dirs to back up)"
else
    mkdir -p "$BACKUP/config"
    for d in "${CONFIG_DIRS[@]}"; do
        if [[ -e "$HOME/.config/$d" ]]; then
            cp -a "$HOME/.config/$d" "$BACKUP/config/$d"
            backed_up=1
        fi
    done
    if [[ $backed_up -eq 1 ]]; then
        say "Previous configs backed up to $BACKUP"
    else
        rmdir "$BACKUP/config" "$BACKUP" 2>/dev/null || true
    fi
fi

# --- configs -----------------------------------------------------------------
if [[ $DRY_RUN -eq 1 ]]; then
    say "[dry-run] would copy config/ into ~/.config/{$(IFS=,; echo "${CONFIG_DIRS[*]}")}"
else
    for d in "${CONFIG_DIRS[@]}"; do
        mkdir -p "$HOME/.config/$d"
        cp -a "$REPO/config/$d/." "$HOME/.config/$d/"
    done
    # The monitor layout is per-machine: keep the previous file on reinstall.
    # A fresh install still gets the repo default (see above).
    if [[ -f "$BACKUP/config/hypr/monitors.lua" ]]; then
        cp -a "$BACKUP/config/hypr/monitors.lua" "$HOME/.config/hypr/monitors.lua"
        say "Kept existing ~/.config/hypr/monitors.lua (user-owned monitor layout)."
    fi
    say "Configs copied to ~/.config/"
    # Ranger treats rc.conf/rifle.conf/scope.sh as code; keep them private.
    if [[ -d "$HOME/.config/ranger" ]]; then
        chmod 700 "$HOME/.config/ranger"
        chmod 600 "$HOME/.config/ranger/rc.conf" "$HOME/.config/ranger/rifle.conf"
        chmod 700 "$HOME/.config/ranger/scope.sh"
    fi
    if [[ -f "$HOME/.config/Thunar/uca.xml" ]]; then
        chmod 600 "$HOME/.config/Thunar/uca.xml"
    fi
    # Runtime state of the Quickshell shell. Seed only files that do not exist
    # yet; user state is never overwritten by an install/update.
    mkdir -p "$HOME/.config/quickshell/state"
    if [[ -d "$HOME/.config/quickshell/state-defaults" ]]; then
        for f in "$HOME/.config/quickshell/state-defaults"/*; do
            [[ -f "$f" ]] || continue
            base="$(basename "$f")"
            [[ -e "$HOME/.config/quickshell/state/$base" ]] || cp -a "$f" "$HOME/.config/quickshell/state/$base"
        done
    fi
fi

# --- local/bin ----------------------------------------------------------------
if [[ $DRY_RUN -eq 1 ]]; then
    say "[dry-run] would install awww, screen-record.sh and waybar into ~/.local/bin/"
else
    mkdir -p "$HOME/.local/bin"
    cp -a "$REPO/local/bin/." "$HOME/.local/bin/"
    chmod +x "$HOME/.local/bin/awww" "$HOME/.local/bin/screen-record.sh" "$HOME/.local/bin/waybar" "$HOME/.local/bin/record-toggle.sh" "$HOME/.local/bin/wallpaper-picker.sh" "$HOME/.local/bin/gui-switch.sh" "$HOME/.local/bin/qs-cleanup.sh"
fi

# --- fonts ---------------------------------------------------------------------
if [[ $DRY_RUN -eq 1 ]]; then
    say "[dry-run] would install Roboto Mono into ~/.local/share/fonts/43pr/"
else
    mkdir -p "$HOME/.local/share/fonts/43pr"
    cp -a "$REPO/assets/fonts/." "$HOME/.local/share/fonts/43pr/"
    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f >/dev/null
    fi
    say "Roboto Mono installed in ~/.local/share/fonts/43pr/"
fi

# --- wallpaper folder -----------------------------------------------------------
if [[ $DRY_RUN -eq 1 ]]; then
    say "[dry-run] would create ~/Imágenes/Wallpapers (hyprquickpaper path)"
else
    mkdir -p "$HOME/Imágenes/Wallpapers"
    say "Wallpaper folder ready: ~/Imágenes/Wallpapers"
fi

# --- helper permissions ---------------------------------------------------------
if [[ $DRY_RUN -eq 0 ]]; then
    find "$HOME/.config/hypr/scripts" "$HOME/.config/waybar/scripts" \
         "$HOME/.config/quickshell/scripts" \
         -type f \( -name '*.sh' -o -name '*.py' \) -exec chmod +x {} + 2>/dev/null || true
fi

# --- theme (generates the files excluded from the repo) ---------------------------
if [[ $DRY_RUN -eq 1 ]]; then
    say "[dry-run] would run: python3 ~/.config/43pr/bin/theme.py apply"
elif command -v python3 >/dev/null 2>&1; then
    say "Generating theme files (theme.py apply)..."
    if ! python3 "$HOME/.config/43pr/bin/theme.py" apply; then
        warn "theme.py failed; fix the error and run:"
        warn "  python3 ~/.config/43pr/bin/theme.py apply"
    fi
else
    warn "python3 not found. Install it and run:"
    warn "  python3 ~/.config/43pr/bin/theme.py apply"
fi

# --- summary -------------------------------------------------------------------
if [[ $DRY_RUN -eq 1 ]]; then
    say "Dry run complete — nothing was changed. Re-run without --dry-run to apply."
else
    say "Done."
fi

cat <<EOF

Next steps:
  1. Monitors: adapt ~/.config/hypr/monitors.lua for your screens
     (or use ~/.config/hypr/scripts/monitor-ctl.sh mode/scale/primary/reconcile).
     The repo ships the original laptop layout: eDP-1 2880x1800 scale 1.75
     + ASUS VW199 external (HDMI-A-1 or DP-3) at 1440x900@74.98 scale 1.0.
     Never force 1920x1080@120 on this panel: it is not in the EDID.
  2. Wallpaper folder: config/quickshell/hyprquickpaper/config.json points to
     \$HOME/Imágenes/Wallpapers (created by this script) — change it if your
     folder has another name.
  3. Updates: pull the repo and run ./update.sh (copies only changed files,
     backs them up under ~/.config-backups/update-<date>/; supports --dry-run
     and --diff).
  4. Log out and start a Hyprland session (greeter, display manager, or
     'start-hyprland' from a TTY).
  5. Optional pieces:
       Waybar/Lua shim ... docs/waybar-hyprland-lua-shim.md
       hyprlogin greeter . docs/hyprlogin.md
       fingerprint ....... docs/fingerprint.md (+ scripts/fingerprint/instalar.sh)
       hardware notes .... docs/hardware.md

Rollback: your previous configs (if any) are in:
  $BACKUP
EOF
