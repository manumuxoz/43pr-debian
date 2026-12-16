# 43PR dotfiles for Debian 13 (trixie)

> **Status (2026-12-15):** the active desktop is the upstream Quickshell
> shell; Waybar, wofi and the legacy QML shell remain only as an emergency
> fallback (hyprlock is kept only for manual recovery). The login screen is the
> **Quickshell greeter** — the lock reused in greeter mode — with hyprlogin as
> the classic fallback. Settings is the upstream panel: the Debian
> Power/Monitors/Configs pages and the CPU MODE selector are not part of it.
> See `docs/debian-adaptations.md` §22.

[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Debian 13](https://img.shields.io/badge/Debian-13-A81D33?logo=debian&logoColor=white)](packages.txt)
[![Hyprland 0.55](https://img.shields.io/badge/Hyprland-0.55-58E1FF?logo=hyprland&logoColor=black)](#whats-inside)
[![Release](https://img.shields.io/badge/release-v1.2.0-blue.svg)](https://github.com/manumuxoz/43pr-debian/releases)

A Debian 13 adaptation of the [43PR dotfiles](https://github.com/43PR/dotfiles)
rice — *"Hyprland + Quickshell setup"* — running on **Hyprland 0.55 (Lua config
era)** and the upstream **Quickshell 0.3** shell, with a **greetd/Quickshell**
login screen (the lock reused as the greeter, hyprlogin as fallback) and
**fingerprint** unlock. Waybar 0.12 remains only for the emergency legacy shell.

> **Upstream project:** [43PR dotfiles](https://github.com/43PR/dotfiles) —
> https://github.com/43PR/dotfiles — *"Hyprland + Quickshell setup"*, MIT, © 43PR.
> This is an independent Debian 13 adaptation: all credit for the original rice,
> theme engine, QML shell and keybind design goes to the 43PR authors; only the
> Debian port and the hardware/greeter adaptations are new.

Tested on: ASUS Zenbook UX3402VA · Debian 13.7 · Hyprland 0.55.2 · Quickshell
0.3.0 · Waybar 0.12.0 (legacy fallback) · greetd 0.10.3.

> This is a personal setup published as a reference for Debian users. It is not
> affiliated with the 43PR project. Some parts are hardware-specific and are
> documented in [`docs/hardware.md`](docs/hardware.md). Upstream 43PR targets
> Arch-based distributions; everything Debian-related lives in this repository.

## Screenshots

Captures from the author's real desktop. Some show the legacy shell
(Waybar/wofi), which is still available as an emergency fallback; the active
shell is the Quickshell one.

![Desktop with the legacy Waybar bar and the 43PR theme](docs/screenshots/waybar.jpg)

| Legacy wofi launcher | Quickshell settings (`SUPER+I`) |
|---|---|
| ![wofi launcher](docs/screenshots/wofi.jpg) | ![Quickshell settings window](docs/screenshots/quickshell.jpg) |

| Wallpaper picker (`SUPER+W`) |
|---|
| ![hyprquickpaper wallpaper picker](docs/screenshots/wallpapers.jpg) |

| Workspace switcher (legacy wofi) | fastfetch in kitty |
|---|---|
| ![Workspace switcher](docs/screenshots/escritorios.jpg) | ![fastfetch in kitty](docs/screenshots/fastfetch-kitty.jpg) |

## What's inside

| Component | Notes |
|---|---|
| Hyprland config | Lua files (`hyprland.lua`, `keybinds.lua`, `look.lua`, `monitors.lua`, `rules.lua`) |
| Bar | Quickshell 0.3 bar (upstream) in the active shell; Waybar 0.12 + `waybar-ipc-shim.py` only in the legacy fallback |
| Widgets | Quickshell: lock screen (also the greeter), media OSD (volume + media, any MPRIS player), notification panel, brightness/screenshot/recorder OSDs, todo list, power menu, settings window, launcher, side panel, wallpaper picker carousel (`hyprquickpaper`) |
| Theme engine | `~/.config/43pr/bin/theme.py` — palettes, fitted wallpapers (`wallpaper-fit.py`), matugen (optional), greeter sync |
| Launchers / UI | Quickshell launcher and side panel in the active shell; wofi is legacy-only; kitty (dunst is kept only as a fallback) |
| fastfetch | Animated Debian ASCII header when kitty starts; see [`scripts/debian-ascii/`](scripts/debian-ascii/README.md) |
| Camera | `scripts/camera.sh` — V4L2 webcam: floating mpv preview (`SUPER+C`), photo (`s`) and recording (`r`) from inside the window |
| Login screen | **Quickshell greeter** (`config/43pr-greeter/`): the lock screen reused in greeter mode, greetd IPC + fingerprint PAM; hyprlogin remains the classic fallback |
| Patches | hyprlogin unlock-race + PAM-info fixes, libfprint `egismoc` + SDCP reconnect/reliability fixes |

`PowerAgent`, `SettingsCornerTrigger` and `NotepadWindow` were removed from both
shells (the `SUPER+N` notepad bind too). The new Settings panel is the upstream
one, without the Debian Power/Monitors/Configs pages or CPU MODE; the legacy
legacy Power page is manual-only (no background re-apply of the charge limit or Turbo Boost).
See [`docs/debian-adaptations.md` §22](docs/debian-adaptations.md#22-new-quickshell-shell-pure-upstream-settings-and-removed-debian-widgets).

## Debian-specific pieces (why this repo exists)

- **Hyprland 0.55 + Lua config** from trixie-backports (`start-hyprland`).
- **`graphical-session.target` never activates** under `start-hyprland`, so
  hypridle/hyprsunset/portals are started manually — see
  [`docs/debian-adaptations.md`](docs/debian-adaptations.md).
- **Portal dialogs follow the active workspace**: Hyprland 0.55 leaks its
  per-process workspace token into the systemd user environment, so the first
  file chooser from WhatsApp (and polkit prompts) used to open on workspace 1.
  The session unsets the token and forces `xdg-desktop-portal-*` dialogs to the
  active workspace — see
  [`docs/debian-adaptations.md`](docs/debian-adaptations.md).
- **Waybar 0.12 vs Lua dispatchers (legacy fallback)**: the official fix is not
  in any Waybar release yet, so this repo ships an IPC shim for the legacy
  shell — [`docs/waybar-hyprland-lua-shim.md`](docs/waybar-hyprland-lua-shim.md).
- **hyprpaper 0.8.4 crashes on re-apply** → wallpaper handled by the real
  `awww` built under `~/.local`, with a `swaybg`/`awww` shim fallback.
- **Quickshell greeter** (`config/43pr-greeter/`): greetd starts
  `qs -p shell.qml`, a thin wrapper over the real lock
  (`Lock { greeterMode: true }`) that authenticates through `greetd-ipc.py`
  (PAM password + fingerprint) and offers a "Login clásico" link after an auth
  failure — see [`config/43pr-greeter/README.md`](config/43pr-greeter/README.md).
- **hyprlogin** remains installed as the classic fallback and manual recovery
  (Debian build + unlock-race patch) —
  [`docs/hyprlogin.md`](docs/hyprlogin.md) (also available
  [in Spanish](docs/hyprlogin.es.md)).
- **Fingerprint** (EgisTech `1c7a:0587`, also `0584`/`05a5`) with fprintd +
  PAM — [`docs/fingerprint.md`](docs/fingerprint.md) and
  `scripts/fingerprint/instalar.sh` (builds the libfprint fork, installs it in
  `/usr/local`, fixes PAM and the greeter, seals the GNOME Keyring password to
  the TPM2 so the keyring opens after a fingerprint login, and diagnoses with
  `scripts/fingerprint/doctor.sh`).
- **Thunar** (default file manager, `SUPER+E`) opens kitty from "Abrir
  terminal aquí" and Ranger from "Abrir Ranger aquí"; both actions live in
  `config/Thunar/uca.xml`. `thunar-archive-plugin` + File Roller add
  "Comprimir...", "Extract Here" and "Extract To..." to the context menu.
  **Ranger** (`SUPER+ALT+E`) is the optional TUI companion; `gN`/`gF` open
  Thunar from Ranger — see
  [`docs/debian-adaptations.md`](docs/debian-adaptations.md).
- GNOME is left untouched: GTK global theming is intentionally disabled.

## Install

```bash
# 1. Add trixie-backports and install packages (see packages.txt for the
#    full list and versions):
sudo apt install -t trixie-backports \
  hyprland hyprland-guiutils hypridle hyprlock hyprpaper hyprpicker \
  hyprsunset xdg-desktop-portal-hyprland quickshell
#    waybar, dunst and wofi are only needed for the legacy fallback.
sudo apt install \
  waybar dunst wofi kitty grim slurp wl-clipboard cliphist \
  brightnessctl playerctl network-manager-gnome polkit-kde-agent-1 \
  swaybg jq imagemagick python3 greetd

# 2. Clone and install into your HOME (backs up existing configs):
git clone https://github.com/manumuxoz/43pr-debian.git
cd 43pr-debian
./install.sh

# 3. Optional, legacy fallback only: let the old Settings → Power page change
#    the CPU profile, Turbo Boost and the battery charge limit without a
#    password (narrow sudoers rule; one-time):
sudo bash scripts/install-power-sudoers.sh

# 4. Optional: install the Quickshell greeter as root. The user installer does
#    not run it; it rewrites /etc/greetd/config.toml and applies on the next
#    boot. hyprlogin remains installed as the fallback:
sudo config/43pr-greeter/install.sh
```

The active upstream Settings panel has no Power, Monitors or Configs pages and
no CPU MODE selector. The legacy fallback
(`~/.local/bin/gui-switch.sh legacy`) still ships the old Power page, which can
read battery data and write the charge limit and Turbo Boost, but `PowerAgent`
is gone: the charge limit and Turbo choice in
`~/.config/quickshell/state/power.json` are no longer re-applied when the shell
starts, and the CPU MODE selector exists only in the legacy System page. The
hardware keeps its current values until they are changed. The battery-health CLI
and the read-only audit still work in the active shell.

See [`docs/power.md`](docs/power.md) for the battery-health tool, the optional
zram installer (`scripts/install-zram.sh`) and the read-only power audit
(`tools/power-audit.sh`).

`install.sh` copies the configs to `~/.config/`, the helper scripts to
`~/.local/bin/`, installs Roboto Mono in `~/.local/share/fonts/43pr/`, and runs
`theme.py apply` to generate the files that are not committed (colors, etc.).
Previous configs are backed up to `~/.config-backups/43pr-debian-<date>/`.
Use `./install.sh --dry-run` to preview the changes, and `./uninstall.sh` to
restore the latest backup.

### Updating

This port **copies** the files into your HOME (it does not symlink the repo),
so pulling the repository does not change the live configuration by itself:

```bash
git pull
./update.sh            # --dry-run to preview, --diff to see the changes
```

`update.sh` copies only new/changed files, backs up every overwritten file
under `~/.config-backups/update-<date>/` (the last five are kept) and re-runs
`theme.py apply`. It never deletes files, never installs packages and never
runs `git pull`; missing packages are only reported. Useful flags:
`--dry-run`, `--diff`, `--skip-theme`, `--skip-packages`, `--reload-hyprland`,
`--reload-waybar`, `--restart-shell`.

Per-user state (`~/.local/state/`, e.g. the global opacity set by
`opacity.sh`) lives outside the repository and is not overwritten on update.

To undo a full installation, `./uninstall.sh` restores the
`~/.config-backups/43pr-debian-<date>/` backup. Update backups are per-file and
are not used by `uninstall.sh`.

### After installing

1. Adapt `~/.config/hypr/monitors.lua` to your screens (or use
   `scripts/monitor-ctl.sh mode/scale/primary/reconcile`). The repo ships the
   original layout: `eDP-1 2880x1800@90 scale 1.75` + ASUS VW199 external
   (`HDMI-A-1` or `DP-3`) at `1440x900@74.98` scale 1.0. Do not force
   `1920x1080@120`: the EDID does not advertise it and the panel goes black.
2. Check `~/.config/quickshell/hyprquickpaper/config.json` — the wallpaper
   folder defaults to `$HOME/Imágenes/Wallpapers` (Spanish locale; the
   installer creates it). Add 26 theme presets to Settings → Themes; to keep
   them after changing the wallpaper, set `override = true` in the theme TOML.
3. Log out and start a Hyprland session (`start-hyprland` from a TTY works;
   the greeter is optional).
4. Optional: Quickshell greeter (`sudo config/43pr-greeter/install.sh`, see
   `config/43pr-greeter/README.md`), hyprlogin fallback (`docs/hyprlogin.md`)
   and fingerprint (`docs/fingerprint.md`).

### Keybinds

See [`config/hypr/SHORTCUTS.md`](config/hypr/SHORTCUTS.md) (a few entries there
still describe the legacy shell). Highlights: `SUPER+SHIFT+Tab` locks (the same
lock the greeter reuses), `SUPER+W` wallpaper picker carousel,
`SUPER+ALT+W` random wallpaper, `SUPER+I` Quickshell settings,
`SUPER+SHIFT+T` todo list, `SUPER+SHIFT+N` notification panel,
`SUPER+SHIFT+M` media panel, `SUPER+SHIFT+E` power menu, `SUPER+R` screen
recording, `SUPER+C` webcam preview, `SUPER+O` opacity menu (focused window by
default, or all windows), `SUPER+SHIFT+O` cycles the focused window's opacity,
`SUPER+SHIFT+D` theme toggle, `SUPER+SHIFT+W` toggles the Quickshell bar.
`SUPER+ALT+SHIFT+F12` switches to the legacy shell and `SUPER+ALT+SHIFT+F11`
returns to the new one.
Everything else is upstream 43PR (vim-style focus, scratchpad, screenshots to
`~/Imágenes/Capturas de pantalla`, media keys…).

## Repository layout

```
config/      files that go to ~/.config/ (hypr, waybar, quickshell, 43pr, …)
local/bin/   helpers that go to ~/.local/bin/ (awww shim, screen-record.sh, gui-switch.sh, legacy Waybar launcher)
assets/      fonts (Roboto Mono)
etc/         system files for the hyprlogin fallback (greetd, hyprlogin, PAM)
patches/     hyprlogin unlock-race + PAM-info fixes, libfprint egismoc build patch (obsolete at fork HEAD)
scripts/     greeter utilities + hyprlogin ABI builder, fingerprint installer/doctor, install-power-sudoers.sh, install-zram.sh
docs/        Debian notes, shim, greeter, fingerprint, hardware and power docs
tools/       upstream-diff.sh, doctor.sh, power-audit.sh (diagnostics), check-links.py (CI)
.github/     CI workflow + hardware-report issue template
packages.txt apt package reference
install.sh   user-level installer (supports --dry-run)
update.sh    copy new/changed files into an existing install (supports --dry-run)
uninstall.sh restores the pre-install configuration
CHANGELOG.md release notes
```

Files generated at install time (`hypr/colors.lua`, `hyprlock-colors.conf`,
`waybar/colors.css`, `wofi/style.css`,
`kitty/matugen.conf`, `btop/themes/43pr.theme`) are **not** committed;
`theme.py apply` recreates them. cava's theme target stays disabled until
Debian ships cava >= 0.10.5.

## Credits and license

This repository is a **Debian 13 adaptation of the [43PR dotfiles](https://github.com/43PR/dotfiles)**
(https://github.com/43PR/dotfiles), MIT © 43PR — most files under `config/`
originate there and keep the upstream MIT license. See [`NOTICE.md`](NOTICE.md)
for the full attribution and [`LICENSES/`](LICENSES/) for the license texts.

The adaptation itself is MIT (see [`LICENSE`](LICENSE)). hyprlogin is
BSD-3-Clause (© 2024 Hypr Development); the Waybar IPC shim works around two
unmerged upstream Waybar PRs; the libfprint patch refers to an LGPL-2.1 project
(patch only — no upstream source is redistributed). No personal wallpapers or
images from the original setup are included in the configuration; the screenshots
in this README show the author's real desktop as-is.
