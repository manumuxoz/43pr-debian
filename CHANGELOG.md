# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Fingerprint login now unlocks the GNOME **Login** keyring instead of asking
  for the account password after the first secret request. The keyring
  password is sealed to the TPM2 with
  `systemd-creds --with-key=tpm2 --tpm2-pcrs=7` in the root-only
  `/var/lib/43pr/keyring/<uid>.cred`; a `pam_exec` session hook in
  `/etc/pam.d/greetd` decrypts it and sends it to gnome-keyring as the user
  before Hyprland starts. If the TPM cannot unseal (Secure Boot/TPM changed,
  credential removed) or the password changed, the hook logs the reason, does
  not block the session, and the normal keyring prompt remains. The hook
  has timeouts, refuses empty passwords, retries only transient errors and
  checks the peer (systemd/gnome-keyring) before sending anything. Managed
  with `43pr-keyring-tpm enroll`, `verify`, `status`, `remove` and `doctor`;
  see `docs/fingerprint.md`. A keyring password distinct from login/sudo is
  recommended. This is independent of libfprint/fprintd: a fingerprint match
  never produces a PAM password.
- `SUPER+ALT+1…0` sends every window on the current workspace to workspace
  1–10, and `SUPER+ALT+S` sends them to the scratchpad (`special:scratch`).
  Windows are moved by object through `hl.dsp.window.move`, so background
  windows and windows on other monitors move too, and focus follows to the
  destination workspace (the scratchpad is shown for `S`). If the destination
  has no tiled windows, the source split tree and its ratios are reproduced;
  if it already has windows, every tiled window is redistributed into a
  balanced split tree with equal areas, avoiding one oversized window. The
  layout logic lives in `config/hypr/move-all.lua`. Spotatui moves to
  `SUPER+ALT+SHIFT+S` to free `SUPER+ALT+S`.
- Per-window opacity: the `SUPER+O` menu now offers presets for the **focused
  window** (the default scope) as well as the existing "all windows" setting.
  The first menu entry switches the scope; the presets below apply to it. With
  no active window the menu applies the global scope directly. The per-window
  choice is applied live through `hl.dsp.window.set_prop` (Hyprland 0.55 no
  longer accepts `hyprctl setprop` as a direct request), sets both `opacity` and
  `opacity_inactive` so the window stays translucent when unfocused, and leaves
  the config untouched. The global value is stored in
  `~/.local/state/hypr/opacity.lua`, which `rules.lua` reads at load time, so
  installs and updates no longer reset it; choosing "all windows" also updates
  windows that already had their own opacity. `SUPER+SHIFT+O` cycles the focused
  window through 100 → 90 → … → 40 → 100 %, and the `opacity.sh` commands
  (`window`, `window-step`, `window-cycle`, `reset`, `global`, `status`) work
  from a terminal. Fullscreen windows remain opaque, matching the existing
  global behaviour.
- Animated Debian ASCII header for fastfetch/kitty (`scripts/debian-ascii/`):
  fixed 22×13 logo, live scanline, fixed system info beside it; it pauses when
  a command runs and scrolls away with the output. The 30×18 and 44×26 arts are
  available with `--art`.
- Settings → System now has a **CPU MODE** selector (Power Saver / Balanced /
  Performance) that writes the ACPI `platform_profile` directly, bypassing
  `power-profiles-daemon`. Available modes are read from the kernel, the
  active one is highlighted, and the CPU badge above the graph refreshes after
  each change. Switching modes is passwordless once the narrow rule from
  `scripts/install-power-sudoers.sh` is installed (one-time `sudo`/`pkexec`).
  The chosen mode is saved in `~/.config/quickshell/state/cpu-profile.json` and
  re-applied when the shell starts, so it survives reboots.
- Settings → **Power** page: live charge/runtime, pack power graph, battery
  health (`charge_full / charge_full_design`), wear, cycle count, capacity in
  Ah/Wh, a 180-day health history, charge-limit presets (60/80/100 %) for
  batteries that expose `charge_control_end_threshold`, a Turbo Boost toggle
  (`intel_pstate/no_turbo`), package temperature, fan and package-throttle
  counters, and the active swap/zram devices. The battery CLI
  (`config/quickshell/scripts/battery-health.py`) also supports
  `status`, `history`, `record`, `report` and `limit`. `PowerAgent` records a
  health sample every six hours to
  `~/.local/state/43pr/battery-history.jsonl` (three-year retention) and
  re-applies the charge limit and Turbo choice saved in
  `~/.config/quickshell/state/power.json` at shell start.
- `scripts/install-power-sudoers.sh` replaces
  `install-cpu-profile-sudoers.sh` and extends the narrow NOPASSWD rule to the
  Turbo and charge-limit sysfs files; the old rule is removed on upgrade.
- `scripts/install-zram.sh`: optional compressed RAM swap
  (`systemd-zram-generator`, `min(ram / 2, 8192)` MiB, zstd) plus the usual
  zram sysctls, with `--dry-run` and `--remove`. Useful on machines without a
  swap partition; it is not compatible with hibernation.
- `tools/power-audit.sh`: read-only battery, CPU, memory, boot, thermal and
  tooling report with concrete suggestions. `tools/doctor.sh` gained a compact
  "Energía y rendimiento" section.
- `docs/power.md` and `docs/power.es.md` document the Power page, the battery
  CLI, zram, thermald, systemd-oomd, boot-time cleanup, the 60 Hz battery mode
  and the one-power-owner rule. Waybar's battery module opens the Power page on
  click and uses the accent colour while charging.
- `SUPER+ALT+Tab` focuses the previously active window, mirroring the
  `SUPER+Tab` previous-workspace toggle. It uses Hyprland's
  `focuscurrentorlast` dispatcher, so pressing it again returns to the window
  you came from.
- `theme.py` renders `~/.config/hypr/colors.lua` from the active palette
  (`accent` at 50% for the active window and 25% for inactive ones) and reloads
  Hyprland; `look.lua` keeps a neutral fallback when the generated file is
  missing.
- Thunar is the default file manager (`SUPER+E`). The repo now deploys
  `config/Thunar/uca.xml` with "Abrir terminal aquí" and "Abrir Ranger aquí"
  actions; both call `kitty` directly. `install.sh`/`uninstall.sh` include the
  new `Thunar` config directory and `update.sh` picks it up automatically.
- Ranger is an optional TUI companion (`SUPER+ALT+E`). `config/ranger/`
  contains the reviewed `rc.conf`, `rifle.conf` and `scope.sh`, with kitty
  image/PDF/video previews, a 25 MiB preview limit, `gio trash` integration
  and `gN`/`gF` mappings that open Thunar.
- `file-roller` (plus `7zip` and `unzip`) is now listed explicitly as the
  archive backend for `thunar-archive-plugin`, so a fresh install offers
  "Comprimir...", "Extract Here" and "Extract To..." in Thunar's context menu.
  Ark and the KDE dependency stack are no longer needed.
- The active desktop is now the **upstream Quickshell 0.3 shell**
  (`config/quickshell/shell.qml`): bar, launcher, side panel, Settings, OSDs,
  todo list, lock, colour picker and display guard. Waybar, wofi and the legacy
  QML shell remain only as the emergency fallback
  (`~/.local/bin/gui-switch.sh legacy`); hyprlock is kept for manual recovery.
- Quickshell **greetd greeter** (`config/43pr-greeter/`): `shell.qml` is a thin
  wrapper that instantiates the real lock with `Lock { greeterMode: true }`, so
  the login screen is identical to the lock opened with `SUPER+SHIFT+Tab`
  (clock, wallpaper, profile picture, password dots, fingerprint status).
  Authentication goes through `greetd-ipc.py`, which speaks greetd's
  length-prefixed JSON protocol, answers PAM `info` with `response: null`,
  forwards `secret`/`visible` prompts and starts `/usr/bin/start-hyprland`
  with the `XDG_SESSION_*` environment. Installed manually as root with
  `sudo config/43pr-greeter/install.sh` (backs up `/etc/greetd/config.toml`);
  hyprlogin remains installed as the classic fallback, reachable from the
  "Login clásico" link that appears only after a failed authentication.
- Shared `MediaService.qml`: the bar, lock, media OSD and lyrics OSD now read
  the same MPRIS player, and queue positions, lyrics sync/search and the
  Spotify CDP queue were fixed.
- Wallpapers are applied full-bleed: the `SUPER+W` picker, the legacy
  hyprquickpaper picker, random wallpaper (`SUPER+ALT+W`) and restore stretch
  the original image over the whole output, so `general:gaps_out` only
  separates tiled windows. `wallpaper-fit.py` remains available as an
  optional manual helper for framed wallpapers but is no longer wired.

### Changed

- The Waybar battery tooltip is now in English and shows only the state, the
  health and the power draw. The `{timeTo}` line (which printed `Plugged` when
  connected) and the `Click: salud de la batería` hint are gone, and the
  plugged state uses `Plugged: N%` with a colon instead of the middle dot.
- Settings → System no longer duplicates the battery and battery-health rows
  at the bottom; battery status, health and the charge limit live only in
  Settings → Power. The CPU/GPU/RAM/load/net graphs and the SENSORS row are
  unchanged.
- Area screenshot now uses the laptop's dedicated capture key (`Fn+F11`,
  `KEY_SELECTIVE_SCREENSHOT` → `XF86SelectiveScreenshot`) instead of
  `SUPER+SHIFT+Delete`. The bind ignores held modifiers (`ignore_mods`) so it
  also works if Super/Shift are still pressed. The key's firmware also emits a
  `Super+Shift+S` macro; that synthetic press is ignored so it no longer moves
  the window to the scratchpad, while a real `SUPER+SHIFT+S` still works. The
  annotate variant stays on `SUPER+CTRL+Delete`.
- Hyprland window borders are disabled (`border_size = 0`): windows are
  separated only by gaps, with rounding and shadows still marking their edges.
  The generated border colours stay available for anyone re-enabling borders in
  `look.lua`.
- `config/hypr/monitors.lua` is now user-owned: `update.sh` no longer
  overwrites the per-machine monitor layout. Manual overrides can live in
  `~/.config/hypr/monitors.local.lua`, which is loaded last.
- The `slurp` area-selection guide uses a neutral white fill and border over
  the dark veil instead of a red highlight.
- The Quickshell bar renders small glyphs with QtRendering and drops the
  net/bt/power offsets that pushed them off-centre; input masks, screen
  reservation, click handling and media-title elision were fixed.
- The Settings window stays mapped for its close animation and takes exclusive
  keyboard focus while open; the side panel focus and input-mask lifecycle was
  fixed as well.
- The upstream Settings pages use Debian package management instead of
  pacman/AUR: updates run `apt-get update` + `apt-get full-upgrade` and count
  with `apt-get -s full-upgrade`; storage cleanup runs `apt-get clean` and
  `apt-get -y autoremove --purge`; cursor themes install through `apt-get` and
  are removed with `dpkg -S` + `apt-get purge`; OCR languages install
  `tesseract-ocr-<code>` through `pkexec /usr/bin/apt-get`. Flatpak is
  unchanged.
- Lock and greeter backgrounds are full-bleed: `Lock.qml` stretches the
  original wallpaper (or the screenshot) over the whole surface, with no
  `gaps_out` inset, matching the desktop. The greeter compositor matches the
  session outputs (eDP-1 at 1.75 on `0x0`, HDMI-A-1 at 1.0 on `1646x0`), so UI
  density and the full-screen background match the normal lock on both
  displays.
- `SUPER+SPACE` computes the 70% floating geometry in logical units
  (`monitor.width / monitor.scale`) instead of physical pixels. On the
  1.75-scaled laptop a tiled window now floats centred at 1152×720 in
  (247,154) instead of a 2016×1261 box that overflowed the screen and left the
  window off-centre. Only the tiled → floating transition gets the geometry;
  unfloating never moves the window, and the pinned media/lyrics desktop cards
  stay floating (their own pin button owns pin/unpin).
- `theme.py` recolours the full Papirus default-blue alias closure
  (`folder-videos`, `user-desktop`, `user-home`, `folder-downloads`, …),
  weights the reference body blue correctly and scans the Papirus tree once per
  generation, alternating `43pr-icons-a`/`43pr-icons-b` so GTK reloads the
  icons.
- Efficiency: the lock/greeter defer MPRIS behind a `Loader`, skip the `getent`
  user probe in greeter mode, read weather from the side-panel cache and decode
  the background at surface size; the bar polls `nmcli` every 30 s, Wi-Fi radio
  state every 5 minutes and re-asserts its input mask every 2 s; the dead
  `wttr.in` request was removed. The optional `wallpaper-fit.py` helper uses
  draft JPEG decode, RGB output, `reducing_gap=2.0` and a 256 MB cache cap.

### Fixed

- The Quickshell bar clock is back at the top centre. The bar defaults (in
  `Bar.qml` and in Settings → Bar) now put all modules on the top edge
  (`start` stats, `centre` clock/weather/tasks, `end` status) instead of
  splitting the clock into a left vertical bar. Resetting the bar no longer
  creates a second edge bar with the clock at middle-left. The live state was
  migrated to `layout.top.center = clock,weather,tasks` with the other edges
  empty.
- Settings → Keybinds no longer creates doubled actions. Hyprland runs every
  bind that matches a chord, so the old editable defaults (side panel `S`,
  lock `Tab`, notes `C`, opacity `O`) fired together with the scratchpad,
  previous-workspace, camera and opacity-script binds. The editable defaults
  now match `keybinds.lua` (side panel `GRAVE`, lock `SHIFT+Tab`, power
  `SHIFT+E`, notes `SHIFT+T`, opacity `O`, theme `SHIFT+D`) and the page
  refuses a chord already used by another editable, custom or fixed bind
  (normalised so modifier order does not matter), both when editing a
  built-in row and when saving the new-bind form.
- `SUPER+O` opens only the Quickshell opacity launcher; the duplicate wofi
  `opacity.sh` menu bind was removed. Per-window opacity remains on
  `SUPER+SHIFT+O` (cycle) and `opacity.sh window N`.
- Screenshots now require SUPER: `SUPER+Delete` captures the full monitor
  set and `SUPER+Shift+Delete` the area, so plain `Delete` and `Shift+Delete`
  reach the applications again (Delete and Cut). `SUPER+CTRL+Delete` keeps
  annotating and `Fn+F11` remains the laptop area key. OCR stays on the
  original `Shift+F12` because the SUPER variant did not reach the compositor
  from the physical keyboard on this machine.
- The bar notification icon is a dedicated Tabler bell (`U+EA35`) with a 9 px
  badge at (+6,-6) instead of the MDI bell plus oversized badge. The old badge
  covered part of the bell and broke its optical centring; it now matches the
  size and spacing of the other bar glyphs.
- The wallpaper carousel keeps the centred tile selected when it opens even if
  the pointer already rests over another tile: the first hover event (and any
  repeat within 2 px) is ignored, so Enter applies the centred wallpaper.
  Arrows + Enter and clicking still select and apply the expected tile.
- Settings → Network no longer lists the same Wi-Fi network several times.
  `nmcli device wifi list` prints one line per BSSID, so an SSID broadcast by
  several access points (2.4/5/6 GHz bands, repeaters, mesh nodes) was added
  once per radio. The page now merges rows by SSID, keeping the strongest
  signal and the union of the connected and secured flags, and shows the
  active network first. The toggle now follows the radio's real state: turning
  it off clears the list and any open password prompt, turning it on reloads
  the list, and a scan that was already running can no longer repopulate the
  page after Wi-Fi was disabled. Connect and disconnect commands refresh the
  page once instead of once per output stream.
- The greeter no longer dies after compiling hyprlogin against the wrong
  hyprutils ABI. On Debian 13 backports `/usr/bin/Hyprland` uses
  `libhyprutils.so.12`, while the current `libhyprutils-dev` compiles against
  `.13`; a `.13`-linked hyprlogin exited immediately and greetd logged
  `client loop failed: Broken pipe`, leaving the login screen without a
  client. `scripts/greeter/build-hyprlogin12.sh` detects the compositor's
  soname, builds against it (temporarily installing `libhyprutils-dev` 0.13.1
  and restoring it afterwards), applies the unlock-race and PAM-info patches,
  and installs the binary. `scripts/fingerprint/instalar.sh` now preserves an
  already patched, ABI-matching hyprlogin instead of rebuilding it blindly.
- Fingerprint unlock and login no longer "disable themselves". The root cause
  was `ldconfig` sorting `libfprint-2.so.2.0.0.bak-fork` above the real
  `libfprint-2.so.2.0.0`, so fprintd loaded an old build without the SDCP
  reconnect fix. `scripts/fingerprint/instalar.sh` now builds the fork with the
  reconnect/reliability fixes and installs it in `/usr/local` (so `apt upgrade`
  of `libfprint-2-2` cannot replace it), moves stale backups out of the
  library directories, keeps the sensor powered with a udev rule, adds an
  fprintd drop-in without the systemd start-rate-limit, fixes
  `/etc/pam.d/greetd` (`success=end` is not valid PAM syntax and rejected
  correct passwords; it is now `pam_nologin` + `pam_fprintd sufficient`),
  rebuilds hyprlogin with the unlock-race patch and the greetd PAM-info
  response fix, and adds `scripts/fingerprint/doctor.sh`. The local fork also
  carries the periodic
  identify re-arm (a lock screen left open no longer loses the first touch),
  thermal-timer, EC key-width and task-SSM fixes; full notes in
  `docs/fingerprint.md`.
- Clicking a workspace icon in Waybar now keeps working after a manual
  `waybar` restart. A plain `/usr/bin/waybar` launched inside the session
  bypassed `waybar-start.sh`, so Waybar sent the legacy `dispatch workspace N`
  command straight to Hyprland 0.55 and the click did nothing. The new
  `~/.local/bin/waybar` launcher forwards manual invocations to
  `waybar-start.sh` while a Hyprland Lua session is active; use
  `WAYBAR_NO_SHIM=1 waybar` to start the plain binary for debugging.
- The hypridle suspend-on-battery listener now treats USB-C chargers as AC
  power. It checked only `ADP1`, so a charger connected through a USB-C port
  (`ucsi-source-psy-*`, `type=USB`, `online=1`) still let the 15-minute
  timeout suspend the laptop.
- hyprlock's fingerprint `retry_delay` is now 750 ms. The EgisTech sensor is a
  "press" reader, and the previous 250 ms restarted verification before the
  finger was lifted after a `verify-no-match`. The fingerprint block and the
  known hyprlock 0.9.6 teardown issues are documented in
  `docs/fingerprint.md`.
- Portal dialogs (the file chooser used by WhatsApp and other apps) no longer
  open on workspace 1 the first time. `hyprland.lua` was propagating Hyprland's
  per-process `HL_INITIAL_WORKSPACE_TOKEN`/`HL_EXEC_RULE_TOKEN` into the systemd
  user environment with `dbus-update-activation-environment --all`, so
  D-Bus-activated services such as `xdg-desktop-portal-gtk` inherited the
  workspace of the login session. The session now disables
  `misc:initial_workspace_tracking`, unsets the tokens before propagating the
  environment, and `rules.lua` forces `xdg-desktop-portal-*` dialogs to the
  active workspace. The second dialog already worked because the initial
  workspace token is single-use.
- The animated Debian header now only renders when the complete fastfetch
  information fits beside the logo. In smaller terminal windows it shows
  nothing instead of clipping the info or printing a reduced variant. Resizing
  below the required size clears the header and stops the animation.
- The external ASUS VW199 no longer stays powered on with a black screen. The
  repo preset forced `1920x1080@120`, a mode the EDID does not advertise;
  Hyprland accepted it and the panel could not display it. The default is now
  `1440x900@74.98`, with a wildcard `preferred` fallback for unknown outputs.
  `monitor-ctl.sh` validates every exact mode against `availableModes`,
  refuses to persist unsupported live modes, repairs them in `scale`/`primary`,
  and has a new `reconcile` command that runs on start and monitor hotplug. The
  Quickshell monitor page warns when the current mode is unsupported and offers
  a one-click "Preferred" reset.

- Notification sound and Do Not Disturb toggles now reach every running
  Quickshell instance. With a leftover session on another VT, the oldest
  instance keeps owning `org.freedesktop.Notifications` and kept its own
  in-memory state, so turning sound off in the active session had no effect.
  The state file is now watched and reloaded on change. `doctor.sh` also warns
  when more than one Quickshell is running.
- Waybar no longer stacks duplicate bars on the external monitor. Applying a
  theme used to send `SIGUSR2`; in Waybar 0.12 that reload re-registers the
  monitor callbacks, so every later DPMS cycle or monitor source change added
  another bar (upstream #3344 and #4336). The theme engine now performs a full
  restart through `hypr/scripts/waybar-restart.sh`.
- Area screenshots (`SUPER+SHIFT+Delete` and `SUPER+CTRL+Delete`) no longer
  include `slurp`'s selection overlay: the wrapper waits 200 ms after the
  selection so Hyprland repaints without it before running `grim`.
- The gap between the Waybar notification bell and the volume indicator now
  matches the spacing of the other right-side modules. The bell glyph leaves
  more side bearing inside its box than the speaker, so it looked tighter.
- The battery power graph in Settings → Power now plots its samples. The graph
  stored plain numbers while the shared sparkline expected objects, so every
  point fell back to zero and the line was invisible. It also repaints when
  the scale changes.
- The Power page and `PowerAgent` no longer shift sysfs fields when one of them
  is missing: `power-info.sh` always prints nine lines, but trimming the whole
  output dropped a leading or trailing empty value and discarded the rest of
  the performance data (or restored the charge limit to the wrong field on
  non-Intel machines). Missing battery values are also shown as `—` instead of
  `0`, and an unreadable charge-limit file no longer displays a bogus 0 %.
- `battery-health.py` now detects batteries that do not expose `present`,
  treats every USB power supply (`USB`, `USB_PD`, `USB_PD_DRP`, `USB_CDP`, …)
  as a charger like the suspend listener already did, and falls back to the
  `power_supply/temp` attribute (tenths of a degree) when the battery has no
  hwmon sensor. `tools/power-audit.sh` scales that `temp` attribute correctly
  instead of printing 450 °C for 45 °C.

### Removed

- `PowerAgent.qml`, `SettingsCornerTrigger.qml` and `NotepadWindow.qml` were
  removed from both the new Quickshell shell and the legacy fallback; the
  `SUPER+N` notepad bind is gone too. The new Settings panel is the upstream one
  (no Debian Power/Monitors/Configs pages or CPU MODE), and the legacy
  `SettingsPages/PowerPage.qml` is manual-only: the charge limit and Turbo
  choice in `~/.config/quickshell/state/power.json` are no longer re-applied at
  shell start (the page still writes them when used). The Unreleased Added/Changed entries above that describe the CPU MODE
  selector, the Power page and its Waybar integration document the state before
  this removal. See `docs/debian-adaptations.md` §22 and `docs/power.md`.
- The wlogout power menu and its `SUPER+ºª` bind were removed. The Quickshell
  PowerMenu (`SUPER+SHIFT+E`, the Waybar power icon and the top-right hot
  corner) remains as the single power/lock menu. This also drops the
  `wlogout` package dependency, its GTK stylesheet and icon set, the
  `wlogout/colors.css` theme target and the related Settings → Configs page.

## [1.2.0] - 2026-10-23

### Added

- Quickshell notification panel replaces dunst as the session daemon: native
  `NotificationServer`, top-right toasts, persistent history
  (`~/.cache/43pr/notifications.json`, last 100 entries), Do Not Disturb, sound
  toggle and battery alerts. `SUPER+SHIFT+N` or the Waybar bell opens the panel;
  right-click toggles DND and middle-click clears the history.
- Quickshell widgets: MediaOSD with cover art, player controls and cava; Todo
  list with natural-language reminders; PowerMenu (also reachable from the
  top-right hot corner and the Waybar power icon); RecorderOSD for `wf-recorder`.
- Lazy page loading for the Settings window (the page is destroyed 20 seconds
  after closing) and sidebar search with `Ctrl+F`.
- Debian-native storage cleanup: APT cache and autoremove, journal, Flatpak,
  trash, clipboard history and thumbnails.
- Theme catalogue with 26 upstream presets plus a btop target. The theme engine
  derives the Waybar/wlogout tokens (`wb_*`/`wl_*`) and updates the appearance
  mode without touching the global GTK configuration.
- Copy-model `update.sh` with `--dry-run`, `--diff`, per-file backups, a package
  report and optional Hyprland, Waybar and Quickshell reloads.
- Read-only `tools/doctor.sh`.
- Screenshot annotation with swappy (`SUPER+CTRL+Delete`), area-selection
  feedback in the Quickshell OSD, and random wallpaper (`SUPER+ALT+W`) that also
  refreshes the lock and login backgrounds.
- Waybar notification/DND and Todo badges; MediaOSD shortcut
  (`SUPER+SHIFT+M`).

### Changed

- Waybar: the battery shows only its icon; right-side modules share consistent
  spacing; hover changes color only (no `font-size` changes); the MPRIS marquee
  updates every second and skips duplicate JSON.
- Lock is now `SUPER+SHIFT+Tab`; `SUPER+Tab` switches between the current and
  previous workspace.
- `SUPER+SHIFT+N` opens the notification panel instead of the old wofi history.
- `xed` was replaced by `xdg-open`.
- `update.sh --reload-waybar` now performs a full Waybar restart.
- MediaOSD now picks up every MPRIS player instead of a hardcoded list of music
  apps, so video players (Stremio, VLC, mpv, …) and any other media app show up
  too. The "Music players only" filter was removed.

### Removed

- Rofi configuration and theme targets, plus the unused autoclicker bind.
- Dunst is no longer started; it stays installed only as a fallback.
- The old wofi notification-history helper.

### Fixed

- The clock calendar tooltip no longer races with hover resizing (Waybar
  #4917).
- The top-right hot corner reliably opens the PowerMenu through the new
  `powermenu open` IPC (`show` collided with the `qs ipc show` subcommand).
- Screenshot selection gives immediate feedback, rejects stacked `slurp`
  overlays and uses a high-contrast overlay.
- Random wallpaper updates the lock/login background without recoloring the
  palette.
- The theme engine no longer warns when `pkill` finds no process, respects
  `XDG_STATE_HOME`, and fullscreen windows stay opaque when the opacity menu is
  used.

## [1.1.0] - 2026-10-15

### Added

- Webcam support (`config/hypr/scripts/camera.sh` + `camera-mpv.lua`):
  `SUPER+C` opens a floating `mpv` preview; with the window open, `s` takes a
  photo and `r` starts/stops a video. It captures straight from the UVC device
  over V4L2 with the already-installed `mpv`, and recordings are re-encoded by
  `ffmpeg` from a FIFO so the single-reader device is respected — no extra
  packages are needed.
- Screenshots in the READMEs (`docs/screenshots/`), including a desktop capture
  usable as the GitHub social preview.

### Fixed

- Lock screen and greeter wallpaper are framed like the desktop again: when
  ImageMagick is not installed, `theme.py` now stretches the lock wallpaper with
  Pillow (`python3-pil`) instead of falling back to the un-stretched original
  (which hyprlock cropped).
- `hyprquickpaper` previews wallpapers again: the thumbnail cache falls back to
  Pillow (new `thumbnail.py`) when `magick`/`convert` are missing, so the SUPER+W
  carousel no longer shows "Caching" forever.

## [1.0.0] - 2026-10-06

First public release: Debian 13 (trixie) adaptation of the
[43PR dotfiles](https://github.com/43PR/dotfiles).

### Added

- Hyprland 0.55 Lua configuration adapted from 43PR (`config/hypr/`).
- Waybar 0.12 setup (`config/waybar/`) plus `waybar-ipc-shim.py`, a bridge
  between the legacy Waybar dispatchers and the Hyprland 0.55 Lua dispatchers
  (`hl.dsp.*`), since the official fix is not in any Waybar release yet.
- Quickshell 0.3 widgets (volume/brightness/screenshot OSDs, settings window,
  `hyprquickpaper` wallpaper picker) and the `theme.py` theme engine with
  greeter theme sync.
- greetd/hyprlogin login stack (`etc/`, `scripts/greeter/`) with fingerprint
  PAM integration and a rescue path back to SDDM.
- Patches: hyprlogin unlock-race fix (`patches/hyprlogin-0.3.0-unlock-race.patch`),
  libfprint EGIS/`egismoc` build fix.
- Debian notes, Waybar shim, greeter, fingerprint and hardware docs (`docs/`).
- `install.sh` user-level installer with backup, `--dry-run` and `--help`.
- `uninstall.sh` to restore the pre-install configuration.
- `tools/upstream-diff.sh` (diff against the upstream 43PR repo) and
  `tools/check-links.py` (CI link checker).
- CI workflow (ShellCheck, Python syntax, personal-data guard, link check) and
  a hardware-report issue template.

### Known issues

- `hyprpaper` 0.8.4 (trixie-backports) crashes when re-applying the wallpaper;
  this setup uses `swaybg` instead (`docs/debian-adaptations.md`).
- The Waybar Lua-dispatch fix (upstream PRs #5013, #5231) is not in any released
  Waybar version yet, hence the IPC shim.

[1.2.0]: https://github.com/manumuxoz/43pr-debian/releases/tag/v1.2.0
[1.1.0]: https://github.com/manumuxoz/43pr-debian/releases/tag/v1.1.0
[1.0.0]: https://github.com/manumuxoz/43pr-debian/releases/tag/v1.0.0
