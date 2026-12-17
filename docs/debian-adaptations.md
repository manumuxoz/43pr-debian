# Debian 13 (trixie) adaptations

The upstream [43PR dotfiles](https://github.com/43PR/dotfiles) target Arch-based
distributions. This document lists everything that had to change to make the
rice work on Debian 13 with Hyprland 0.55 from `trixie-backports`.

Since 2026-12-15 the default greetd greeter is the Quickshell lock wrapper
described in §23. `hyprlogin` remains installed as the fallback and manual
recovery greeter.

## 1. Packages come from trixie-backports

Hyprland, hyprlock, hypridle, hyprpaper, hyprsunset, hyprpicker,
hyprland-guiutils, xdg-desktop-portal-hyprland and Quickshell are only available
in `trixie-backports`. Install them with `apt install -t trixie-backports …`
(see `packages.txt`).

## 2. Hyprland 0.55 uses Lua configuration

The classic `hyprland.conf` was replaced by a Lua API (`hl.config`, `hl.bind`,
`hl.monitor`, `hl.on`, …). The session is started with the Debian entrypoint
`/usr/bin/start-hyprland`, which loads `~/.config/hypr/hyprland.lua` (and the
files it requires: `monitors.lua`, `keybinds.lua`, `look.lua`, `rules.lua`).

## 3. `graphical-session.target` never activates under `start-hyprland`

Because `start-hyprland` does not integrate with the systemd user session,
units bound to `graphical-session.target` (portals, idle daemons, etc.) are not
started. Workarounds used here:

- `dbus-update-activation-environment --systemd --all` at session start so the
  portals can find the Wayland environment.
- `hypridle`, `hyprsunset` and the rest are launched explicitly from
  `hyprland.lua` (`hl.on("hyprland.start", …)`).
- `hypridle` is not run as a systemd unit for the same reason.

`dbus-update-activation-environment --all` also copied Hyprland's per-process
`HL_INITIAL_WORKSPACE_TOKEN` into the systemd user environment. D-Bus activated
services (notably `xdg-desktop-portal-gtk`) inherited it, so their first window
was placed on the workspace the token pointed to — usually workspace 1, the
workspace active when the token was created at login — instead of the active
one. The token is single-use, which is why the second dialog already opened on
the right workspace. The session now sets
`misc:initial_workspace_tracking = 0`, unsets `HL_INITIAL_WORKSPACE_TOKEN` and
`HL_EXEC_RULE_TOKEN` before propagating the environment, and `rules.lua` forces
`xdg-desktop-portal-*` dialogs to the active workspace as a safety net.

## 4. polkit agent path

Debian installs the KDE polkit agent under a multiarch path, which differs from
what the rice expects:

```lua
hl.exec_cmd("/usr/lib/x86_64-linux-gnu/libexec/polkit-kde-authentication-agent-1")
```

## 5. hyprpaper 0.8.4 crashes when re-applying a wallpaper

The backports build segfaults when a wallpaper is applied a second time, and the
rice normally uses `awww` (Arch-only). The Debian fallback is:

- `scripts/wallpaper-restore.sh` prefers the real `awww` binary when it is
  installed; otherwise it sets the wallpaper with **swaybg** (`-m stretch`,
  matching the login screen framing).
- `~/.local/bin/awww` is a small shim kept for compatibility: it uses the real
  binary when present and otherwise falls back to the swaybg-based path.
- `hyprpaper.conf` is kept minimal; `theme.py` triggers the wallpaper update.

## 6. hyprsunset instead of gammastep

Upstream uses `gammastep` for the night light. Debian ships `hyprsunset`:
`scripts/nightlight-toggle.sh` toggles it, stores the state/kelvin between
sessions and restores it at login with `--restore`.

## 7. GTK theming is isolated from GNOME

GNOME is kept untouched on the same machine:

- `GTK_THEME=Adwaita:dark` is exported **only** inside the Hyprland session.
- The `gtk3`/`gtk4` targets in `~/.config/43pr/targets.toml` are disabled, so
  `theme.py` never rewrites the user's global GTK settings.

## 8. Fractional scaling 1.75 and XWayland

The panel runs at 1.75 scale. To avoid rounding and blurry X11 apps:

- `debug.disable_scale_checks` (Hyprland would otherwise force integer-ish
  scales in some cases).
- `xwayland.force_zero_scaling = true`.

## 9. Quickshell launcher and legacy wofi (rofi dropped)

The upstream rice uses **rofi** for the launcher. Here the active shell uses the
upstream **Quickshell AppLauncher**; **wofi** remains the launcher and workspace
switcher for the legacy fallback (its cache/ordering is managed by
`scripts/workspace-switcher.sh`). **rofi is not used at all** in this port, so
it is not part of the package list nor of the theme engine targets.

## 10. Waybar 0.12 cannot talk to Hyprland 0.55 Lua dispatchers (legacy)

Trixie ships Waybar 0.12, which sends legacy `dispatch` commands over the
Hyprland IPC socket; 0.55 expects Lua. The official Waybar fix is not in any
release yet, so this repo ships an IPC shim for the legacy fallback — full
details in [`waybar-hyprland-lua-shim.md`](waybar-hyprland-lua-shim.md).

## 11. greetd and VT 7

Debian's `getty@tty7` uses the same VT that greetd wants, so
`/etc/greetd/config.toml` sets `vt = 7` explicitly and the note is kept next to
it. Since 2026-12-15 the default session command is
`/etc/43pr-greeter/start-greeter.sh`, the Quickshell greeter described in
§23; install it manually with `sudo config/43pr-greeter/install.sh`.
[`hyprlogin.md`](hyprlogin.md) still covers the classic `hyprlogin` fallback.

## 12. hyprlogin build on trixie

`hyprlogin` (greetd greeter forked from hyprlock) has no Debian package. Build
dependencies and the local unlock-race patch are documented in
[`hyprlogin.md`](hyprlogin.md). It remains installed as the fallback and
manual recovery greeter behind the Quickshell default (§24).

## 13. wf-recorder is not packaged in Debian

`SHORTCUTS.md` documents extracting the `wf-recorder` binary under
`~/.local/opt`; `local/bin/screen-record.sh` wraps it for the legacy shell. The
active shell uses `local/bin/record-toggle.sh`, which prefers the locally built
`gpu-screen-recorder` and falls back to the same `wf-recorder` binary.

## 14. Camera: V4L2 + mpv/ffmpeg instead of libcamera

The webcam is a standard UVC device, so the PipeWire/libcamera stack is not
needed: `config/hypr/scripts/camera.sh` captures straight from `/dev/video0`
with `mpv` — already in the base install — for the `SUPER+C` preview. Photos
and recordings are driven from inside the window by `camera-mpv.lua`
(`s` / `r`). Because V4L2 admits a single reader, a recording is remuxed by
`mpv` to a FIFO and a background `ffmpeg` re-encodes it to H.264 MP4.

## 15. Upstream themes with Waybar (legacy fallback)

Upstream dropped the Waybar (`wb_*`) colour tokens from its presets when it
moved to a Quickshell-only shell. The legacy fallback still renders Waybar, so
`theme.py merged()` derives those keys from each theme's semantic colours
(panel, accent, danger…) instead of falling back to `default.toml`.
The 26 imported presets keep upstream's `override = false`: a wallpaper change
regenerates the palette. Set `override = true` in a theme TOML to pin it.

Presets are applied with `theme.py preset <id>` or from Settings → Themes.
After writing `~/.config/waybar/colors.css`, the engine restarts Waybar through
`hypr/scripts/waybar-restart.sh` instead of sending `SIGUSR2`: in Waybar 0.12
the reload re-registers the monitor callbacks, so a later DPMS cycle or monitor
source change stacks extra bars on the external output (upstream #3344 and
#4336). btop 1.3.2 is compatible with the generated theme
(`color_theme = "43pr"` in `~/.config/btop/btop.conf`); cava's target stays
disabled because Debian 13 ships cava 0.10.4, which lacks `theme =` support.
Hyprland window borders are disabled (`border_size = 0`): windows are separated
only by gaps and are still delineated by rounding and shadows. `theme.py` keeps
writing `hypr/colors.lua` with the theme's `accent` colour at 50% for active
windows and 25% for inactive ones, so borders can be re-enabled by raising
`border_size` in `look.lua`.

## 16. Editors: xdg-open instead of xed

`xed` is not packaged in Debian, so the Quickshell config pages open files
with `xdg-open` (honours the user's default application).

## 17. Updating: copy model, not symlinks

Upstream's `install.sh`/`update.sh` use symlinks and `pacman`. This port keeps
copying files into `~/.config`, so a `git pull` does not update the live
configuration by itself: run `./update.sh` afterwards. It copies only
new/changed files, backs them up per file under
`~/.config-backups/update-<date>/` (never `43pr-debian-*`, so `uninstall.sh`
keeps working), regenerates the theme and never deletes files or installs
packages. `--dry-run`, `--diff`, `--skip-theme`, `--skip-packages`,
`--reload-hyprland`, `--reload-waybar` and `--restart-shell` control its
behaviour. `config/hypr/monitors.lua` is the exception: it is per-machine
layout and is never overwritten by `update.sh` (or by a reinstall). Change it
with `hypr/scripts/monitor-ctl.sh mode/scale/primary/reconcile` or use
`~/.config/hypr/monitors.local.lua` for manual overrides.

## 18. Pack 3: extra Quickshell widgets and Settings lifecycle

Upstream's full MediaOSD replaces the old volume OSD (playerctl + cava, cover
art, transport controls and its own settings panel; state lives in
`~/.config/quickshell/state/mediaosd-state.json`). It accepts every MPRIS
player, not only music apps: video players (VLC, mpv, Stremio) and browser media
appear as soon as they expose an MPRIS interface. The old "Music players only"
toggle was removed. Three more upstream widgets were ported:

- **Todo** — task list with reminder parsing, on `SUPER+SHIFT+T`
  (`qs ipc call todo toggle`).
- **PowerMenu** — the power menu, on `SUPER+SHIFT+E`
  (`qs ipc call powermenu toggle`); the Waybar power icon (legacy fallback)
  opens the same menu; logout dispatches `hl.dsp.exit()`.
- **RecorderOSD** — REC indicator polling `screen-record.sh`'s
  `/tmp/osu-rec.pid` (every 2 s when idle, 1 s while recording).

In the legacy fallback, Waybar gained two custom modules: the bell opens the
Quickshell notification panel (right-click toggles Do Not Disturb, middle-click
clears the history) and the todo badge shows pending tasks (red when a reminder
is overdue; click opens Todo). The full media panel is also available on
`SUPER+SHIFT+M`.

Their layer namespaces (`mediaosd`, `mediaosd-settings`, `todo`, `powermenu`,
`powermenu-settings`, `recorder-osd`) are added to `rules.lua` so they keep the
blur that used to come from the generic `quickshell` rule.

Settings keeps its always-mapped design, but the page `Loader` is only active
while the window is open (`mounted` + `keepAliveMs`, 20 s), so page timers
(`gpu-usage.py`, `/proc/net/dev`) stop once Settings is closed. The sidebar has
a search box (type to filter pages, `Ctrl+F` to focus, `Escape` clears/hides,
`Return` jumps to the first match).

Storage cleanup actions are Debian-native: APT CACHE (`apt-get clean`), APT
AUTOREMOVE (`apt-get autoremove --purge`), JOURNAL (`journalctl
--vacuum-time=7d`) and FLATPAK UNUSED, all through `pkexec`.

`install.sh`/`update.sh` create `~/.config/quickshell/state/` (gitignored); the
stateful widgets would silently lose their state otherwise.

## 19. Pack 5: annotation, notification history, random wallpaper and doctor

- **Screenshots with annotation.** `swappy` 1.5.1 is packaged in Debian.
  `screenshot.sh annotate` (bound to `SUPER+CTRL+Delete`) captures an area with
  `slurp` + `grim` to a temporary file and opens it in swappy; `Ctrl+S` saves to
  `~/Imágenes/Capturas de pantalla/` and `Ctrl+C` copies the result. The save
  location is set in `config/swappy/config` (new `CONFIG_DIRS` entry).
- **Notification history.** This was replaced by the Quickshell notification
  panel; see section 20.
- **Random wallpaper.** `random-wallpaper.sh` (`SUPER+ALT+W`) picks an image
  from the hyprquickpaper folder, skips the current and the last random one, and
  applies it through real `awww` when available, otherwise through the
  `awww`/swaybg shim. Per the chosen policy it **does not
  recolor the theme**: it reuses the current palette and calls
  `theme.py lock-wallpaper` to refresh the lock/login background; it also records
  the path in `state.json` so `wallpaper-restore.sh` restores it at login.
- **Doctor.** `tools/doctor.sh` is a read-only diagnostic: session, processes,
  commands, Quickshell IPC targets, theme outputs, state, wallpapers, Nerd Font,
  script permissions and Debian packages. Exit code 1 only when a hard check
  fails; optional packages are warnings.

## 20. Quickshell notifications replace dunst

The port now uses upstream `Notifications.qml` as the single notification
daemon. `NotificationServer` owns `org.freedesktop.Notifications`, so
`notify-send` and application notifications keep working; toasts appear at the
top-right and the panel (`SUPER+SHIFT+N` or, in the legacy fallback, the
Waybar bell) shows the persistent history, Do Not Disturb and sound controls.
History is stored in `~/.cache/43pr/notifications.json` (up to 100 entries) and
the panel state in `~/.config/quickshell/state/notifications-state.json`. The bell opens the panel,
right-click toggles DND and middle-click clears the history. The `dunst`
autostart line was removed from `hyprland.lua`; `dunst` remains installed only
as a fallback and must not run at the same time. The old wofi history script was
removed.

## 21. Thunar: file manager, kitty, Ranger and archive actions

Thunar is the default file manager (`SUPER+E`) and Ranger is its optional TUI
companion (`SUPER+ALT+E`). Nautilus is not installed. The integration lives in
the repo, not in ad-hoc scripts:

- **Custom actions:** `config/Thunar/uca.xml` is copied by `install.sh` to
  `~/.config/Thunar/uca.xml`. It defines:
  - **Abrir terminal aquí** — opens kitty in the selected folder, or in the
    parent folder when a file is selected; from the background it uses the
    current folder.
  - **Abrir Ranger aquí** — same folder logic, but starts Ranger in kitty; when
    a file is selected it passes `--selectfile` so Ranger highlights it.
  Thunar runs UCA commands through `/bin/sh -c` and quotes `%f`/`%d`; `%d` is
  the parent directory of the first selected item, not the current folder.
  Review `uca.xml` as code before extending it.
- **exo/Thunar helper:** `config/xfce4/helpers.rc` keeps
  `TerminalEmulator=kitty` for exo-based helpers. The UCA actions call kitty
  directly, so they do not depend on `xfce4-terminal`.
- **Archive actions use File Roller.** `thunar-archive-plugin` adds
  "Comprimir...", "Extract Here" and "Extract To..."; File Roller implements
  the backend. `7zip` and `unzip` cover additional formats. Ark is not needed
  and is not installed. File Roller still depends on
  `libnautilus-extension4`; that library is kept even though Nautilus is gone.
  The Spanish "Comprimir..." label is a local `.mo` translation override on
  this machine; a package upgrade may restore the upstream "Crear archivador"
  wording, and `install.sh` does not modify `/usr`.
- **Ranger:** `config/ranger/{rc.conf,rifle.conf,scope.sh}` is copied by
  `install.sh`, with `700`/`600` permissions. Previews use the kitty graphics
  protocol for images, PDF and video (25 MiB limit); `gio trash` shares
  Thunar's FreeDesktop trash. `gN` opens the current directory in Thunar and
  `gF` opens Thunar with the highlighted file selected.
- **Window rules:** `rules.lua` floats Thunar's modal dialogs and auxiliary
  windows, while leaving the main `carpeta - Thunar` window tiled.
- **Archive plugin scope:** it only acts on a selection, not the empty
  background. "Extract Here" creates a containing folder and may overwrite
  existing files; "Extract To..." opens the extraction dialog. Restart Thunar
  (`thunar -q`) after changing the plugin or its translations.

## 22. New Quickshell shell, pure upstream Settings and removed Debian widgets

Since 2026-12-14 the active desktop is the upstream Quickshell shell. This
section is the canonical status note for the shell, the Settings panel and the
removed Debian widgets. Since 2026-12-15 its lock also backs the default
greetd greeter (§23).

- `config/quickshell/shell.qml` mounts the upstream bar, launcher, side panel,
  settings, OSDs, todo, lock, color picker and display guard.
- `config/quickshell/shell-legacy.qml` is the emergency fallback: the old flat
  QML components (`Legacy*.qml`) plus Waybar. Switch with
  `~/.local/bin/gui-switch.sh legacy`; `gui-switch.sh new` returns to the
  upstream shell. The fallback is never started automatically.
- The **Settings panel is the upstream one**: System, Audio, Display, Keybinds,
  Themes, Bar, Appearance, Side Panel, Launcher, Widgets, Input, Network,
  Bluetooth, Storage and Updates. The Debian Power, Monitors and Configs pages
  and the CPU MODE selector are **not** part of the active panel; they remain
  only in the legacy `SettingsPages/` components.
- **Removed from the new shell and from the legacy fallback:**
  `PowerAgent.qml`, `SettingsCornerTrigger.qml` and `NotepadWindow.qml`. The
  files were deleted and the `SUPER+N` notepad bind was removed; the old
  `~/.local/share/quickshell-notepad/` directory is no longer read. The legacy
  `SettingsPages/PowerPage.qml` is manual-only: with `PowerAgent` gone, the
  charge limit and Turbo choice saved in `~/.config/quickshell/state/power.json`
  are no longer re-applied at shell start (the page still writes them when used). The legacy `SystemPage.qml` still offers
  CPU MODE, but the active shell does not read or apply that stored profile.
- Upstream `UpdatesPage`, `StoragePage`, `InputPage` and `KeybindsPage` were
  migrated to Debian package management: updates use `apt-get update` +
  `apt-get full-upgrade` and count with `apt-get -s full-upgrade`; storage
  cleanup uses `apt-get clean` and `apt-get -y autoremove --purge`; cursor
  themes install through `apt-get` and are removed with `dpkg -S` +
  `apt-get purge`; OCR languages install `tesseract-ocr-<code>` through
  `pkexec /usr/bin/apt-get` and are linked into the local tesseract data
  directory. Flatpak remains cross-distro and is unchanged.
- The lock is Quickshell's lock. Fingerprint uses the user-owned PAM service
  `~/.config/quickshell/pam/43pr-lock-fingerprint` through Quickshell's
  `PamContext`; `hyprlock` remains installed only as a manual recovery tool.
  The greetd greeter runs the same `Lock.qml` in `greeterMode` (§23).
- Dependencies added for the new shell: real `awww`, `mpvpaper` and
  `gpu-screen-recorder` built and installed under `~/.local`, plus local
  `tesseract` and `pactl` wrappers in `~/.local/bin` (Debian alternatives are
  listed in `packages.txt`). The Debian `awww` wrapper falls back to
  `awww-swaybg`/swaybg when the real binary is absent.

## 23. Quickshell greeter reuses the lock screen

Since 2026-12-15 the default greetd session is the Quickshell greeter in
`config/43pr-greeter/`. greetd runs `/etc/43pr-greeter/start-greeter.sh` as
`_greetd`; it starts `start-hyprland` with
`HYPRLAND_CONFIG=/etc/43pr-greeter/hyprland-greeter.lua`, which runs
`/etc/43pr-greeter/start.sh` and then
`qs -p /etc/43pr-greeter/shell.qml`. `shell.qml` is a thin wrapper that
imports `qs.modules.lock` and instantiates `Lock { greeterMode: true }`, so
the greeter is pixel-identical to the lock opened with `SUPER+SHIFT+Tab`
(§22): clock, wallpaper, profile picture, password dots and fingerprint
status. `Lock.qml` switches authentication to `greetd-ipc.py` in greeter
mode.

Root installation is manual and separate from `install.sh`:

```sh
sudo config/43pr-greeter/install.sh
```

The installer backs up `/etc/greetd/config.toml` to
`config.toml.43pr-backup-<timestamp>` and points its default session command
at `/etc/43pr-greeter/start-greeter.sh`. It does not restart greetd (that
would end the running session): reboot, or switch to a TTY and run
`sudo systemctl restart greetd`. Because `_greetd` cannot read the login
user's home, it copies `modules/`, `components/` and `services/` next to
`shell.qml`, installs the profile pictures under `/var/lib/43pr-greeter/imgs`
and puts `lock-state.json`, `bar-state.json`, `hub.json`,
`quickshell-theme.json`, `weather-panel.json` and `TablerIconsBar.ttf` in
`_greetd`'s own directories. Re-run the installer after updating the shell
modules.

`hyprland-greeter.lua` configures eDP-1 at 1.75 (preferred 2880x1800,
logical 1646x1029) and HDMI-A-1 at 1.0 (preferred 1920x1080) at the
session's logical positions (`0x0` and `1646x0`), with
`gaps_out = 3 8 8 8`, `kb_layout = es` and no Hyprland logo or splash. That
keeps LockView's UI factor, DPR and background margins identical to the
normal lock on each output.

## 24. greetd IPC bridge and `hyprlogin` fallback

`config/43pr-greeter/greetd-ipc.py` bridges `Lock.qml` in greeter mode to
greetd's `$GREETD_SOCK`. It speaks greetd's length-prefixed JSON protocol,
answers PAM `info` messages with `response: null` (needed by `pam_fprintd`),
forwards `secret`/`visible` prompts to the lock UI and sends `start_session`
for `/usr/bin/start-hyprland` with the `XDG_SESSION_*` environment from
`config/43pr-greeter/config.json`.

`hyprlogin` remains installed as the fallback and manual recovery greeter
(§11, §12). `start.sh` execs it when Quickshell cannot start. On an
authentication failure or bridge death, the lock shows a small
"Login clásico" link at the bottom; it is hidden during normal login.
Clicking it sends `fallback` to `greetd-ipc.py` (or stops `qs` directly if
the bridge is gone); the helper SIGTERMs `qs` (Quickshell 0.3.2 ignores
`Qt.exit`/`Qt.quit`), and `start.sh` execs `hyprlogin` in the same greeter
compositor.

## 25. Wallpapers and lock backgrounds inside `gaps_out`

Hyprland's `general:gaps_out` (3/8/8/8 in `look.lua`) separates tiled
windows with black margins, so wallpapers and lock backgrounds now leave
the same margins.

- **`wallpaper-fit.py`.** `config/43pr/bin/wallpaper-fit.py` builds a black
  canvas of each output's logical size, stretches the source image into the
  `gaps_out` inner rectangle and applies the result per output with
  `awww img --resize stretch -t none`. The source is deliberately distorted
  rather than cropped so the whole image stays visible inside the margins.
  Gaps are read with `hyprctl getoption general:gaps_out -j` (all 1-4 CSS
  value forms) and default to 3/8/8/8.
- **Wiring.** The `SUPER+W` picker (`modules/wallpapers/commands.sh`), the
  legacy hyprquickpaper picker, `random-wallpaper.sh` (`SUPER+ALT+W`) and
  `wallpaper-restore.sh` use the helper. GIFs bypass it and stay full-bleed;
  if composition fails the callers fall back to plain `awww`.
- **Cache and performance.** Fitted canvases live in
  `~/.cache/43pr/wallpaper-fitted/` (256 MB cap with opportunistic pruning)
  and are keyed by source path/mtime/size, output and gaps. The helper uses
  JPEG draft decoding, RGB composition with `reducing_gap=2.0` and a 5 s
  timeout per `awww` call.
- **Lock and greeter.** They keep using the original wallpaper rather than
  the fitted canvas. `Lock.qml` paints a black base and, when the background
  is the wallpaper (not a screenshot), insets it by the live
  `general:gaps_out` (1-4 value CSS forms) and stretches it to the inner
  rectangle with `Image.Stretch` and `clip`. Screenshot mode uses the full
  surface and is not inset twice. This matches the desktop wallpaper's black
  margins.

## 26. Shell, lock, notification and carousel refinements

Recent shell and lock fixes (commits 2dd13a1, 8e397f7 and 466dfe3) changed
these behaviours:

- **Notification bell.** The bar notification icon is a dedicated Tabler
  bell (`U+EA35` in `TablerIconsBar.ttf`) with a 9 px badge at (+6, -6)
  instead of the MDI bell and oversized offset badge, keeping it optically
  centred and proportional to the other icons.
- **Wallpaper carousel.** The picker ignores the first hover event (a 2 px
  anchor), so the centred tile stays selected on open even when the pointer
  is already resting over another tile. Arrows + Enter and clicking still
  select and apply wallpapers.
- **Pinned desktop cards.** The media and lyrics desktop cards never unfloat
  with `SUPER+SPACE`; their own pin button owns pin/unpin. Ordinary windows
  are centred at 70% of the monitor only on a tiled -> floating transition,
  not when unfloating. The target size and position are computed in layout
  units from the monitor's logical size (`monitor.width / monitor.scale`):
  Hyprland reports monitor dimensions in physical pixels but window geometry
  uses logical units, so on a fractional-scale output the old math produced a
  70% box larger than the screen. On eDP-1 (2880×1800 at 1.75, logical
  1646×1029) a tiled window now floats at 1152×720 in (247,154); on a
  1.0-scale output the values are unchanged.
- **Lock and greeter efficiency.** MPRIS is deferred behind a `Loader` and
  disabled in greeter mode; weather is read from the sidepanel's
  `weather-panel.json` cache instead of being fetched when the lock opens;
  the `getent` user probe is skipped in greeter mode; the background image
  is decoded at surface size; and the lock's keyboard-layout query runs on
  `CapsLock` (and Hyprland's `activelayout` event), not on every key.

## 27. Performance and packaging follow-ups

- **Polling and timers.** The bar's `nmcli` connection poll moved from 10 s
  to 30 s, Wi-Fi radio state is refreshed every 5 minutes, the bar
  input-mask re-assert timer went from 500 ms to 2 s, and the dead
  `wttr.in` request was removed.
- **Papirus icons.** `theme.py` recolours the full default-blue alias
  closure (`folder-blue*`, `user-blue*` and same-directory aliases such as
  `folder-videos`, `user-desktop`, `user-home`, `folder-downloads`) and
  weights the reference body blue correctly so the dark tab does not wash
  the icons out. It scans the Papirus tree once per generation and
  alternates the generated theme names `43pr-icons-a` and `43pr-icons-b`
  so GTK reloads the icons.
- **Settings packaging.** The upstream Settings pages use `apt-get`,
  `dpkg` and `pkexec` for updates, storage cleanup, cursor themes and OCR
  languages instead of pacman/AUR, as described in §22.

## 28. Keybind defaults and collision checks

Hyprland does not shadow duplicate chords: every bind whose chord matches runs
(`hyprctl binds` lists them all, and a test with two binds on `SUPER+F10`
executed both). The editable rows in Settings → Keybinds and the fixed chords
in `keybinds.lua` therefore share a single source of truth, and the page now
refuses a chord that another bind already uses.

- **Defaults.** The editable defaults match `keybinds.lua`: side panel
  `SUPER+GRAVE`, lock `SUPER+SHIFT+Tab`, power menu `SUPER+SHIFT+E`, notes
  `SUPER+SHIFT+T`, opacity `SUPER+O`, theme `SUPER+SHIFT+D`, camera
  `SUPER+C`. This also removes the old three-way clash on `SUPER+Tab`
  (side panel + lock + previous workspace) and the `SUPER+C` clash between
  notes and the camera.
- **One opacity menu.** `SUPER+O` opens the Quickshell launcher in opacity
  mode and applies the preset to the global opacity; the old wofi
  `opacity.sh` menu bind was removed (the script remains available for
  `window`, `global`, `window-step`, `window-cycle`, `reset` and `status`).
  Per-window opacity stays on `SUPER+SHIFT+O` and `opacity.sh window N`.
- **Screenshots and OCR.** These keep their original keys: full screenshot
  `Delete`, area `Shift+Delete`, annotate `SUPER+CTRL+Delete`, OCR
  `Shift+F12`, plus the laptop's `Fn+F11` area key. The SUPER variants were
  tested and reverted: they fire with synthetic input (`ydotool`) but do not
  reach the compositor from the physical keyboard on this machine. The plain
  keys are captured globally, so applications do not receive Delete,
  Shift+Delete or Shift+F12.
- **Collision check.** `KeybindsPage.qml` keeps a `fixedChords` registry of
  the hardcoded binds (workspaces, focus/move/resize, scratchpad, camera,
  notifications, media, night light, annotate, fallback shell, …). Editing a
  built-in row, rebinding a custom bind or saving the new-bind form compares
  the normalised chord (modifier order ignored) against the editable rows,
  the custom binds and that registry, and keeps listening with an "Already
  used by …" hint instead of writing a duplicate. The registry must be
  updated when a fixed bind is added or removed.
