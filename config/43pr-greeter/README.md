# 43PR Quickshell greeter

Quickshell replacement for the `hyprlogin` greetd greeter. It keeps greetd's
PAM stack (password + fingerprint) and starts the normal Hyprland session.

## How it runs

```
greetd
 └─ /etc/43pr-greeter/start-greeter.sh   (user _greetd)
     └─ start-hyprland + /etc/43pr-greeter/hyprland-greeter.lua
         └─ /etc/43pr-greeter/start.sh
             └─ qs -p /etc/43pr-greeter/shell.qml
                 ├─ qs.modules.lock (the real lock screen, greeterMode)
                 └─ greetd-ipc.py  <->  $GREETD_SOCK
```

`shell.qml` is a thin wrapper around the real lock screen, so the greeter
looks and behaves exactly like the lock opened with `SUPER+SHIFT+Tab`: same
clock, wallpaper, profile picture, password dots and fingerprint status.
`Lock.qml` switches its authentication backend to `greetd-ipc.py` in
`greeterMode`; the installer copies `modules/`, `components/` and `services/`
next to `shell.qml` because `_greetd` cannot read the login user's home.

`greetd-ipc.py` speaks the greetd length-prefixed JSON protocol. It answers
PAM `info` messages with `response: null` (needed by `pam_fprintd`), forwards
`secret`/`visible` prompts to QML, and sends `start_session` for
`/usr/bin/start-hyprland` with the `XDG_SESSION_*` environment.

## Install

```sh
sudo /home/manu/43pr-debian-integration/config/43pr-greeter/install.sh
```

The script copies the files to `/etc/43pr-greeter`, backs up
`/etc/greetd/config.toml`, and points `default_session.command` at
`/etc/43pr-greeter/start-greeter.sh`. It does **not** restart greetd: that
would end the current session. The greeter is active after the next reboot.

To test immediately, switch to a TTY and run `sudo systemctl restart greetd`.

## Fallback

`hyprlogin` is untouched and still installed. `start.sh` falls back to it if
Quickshell cannot start. If greetd authentication fails, the lock screen shows
a small "Login clásico" link at the bottom; it sends a `fallback` command to
the IPC helper, which stops `qs`; `start.sh` then runs `hyprlogin` in the same
greeter compositor. Quickshell 0.3.2 ignores `Qt.exit`/`Qt.quit`, so the
helper terminates its parent process instead. The link is hidden during normal
login so the greeter stays identical to the lock screen. If the greeter ever
fails, switch to a TTY and restore the backup printed by `install.sh`:

```sh
sudo cp /etc/greetd/config.toml.43pr-backup-YYYYMMDD-HHMMSS /etc/greetd/config.toml
sudo systemctl restart greetd
```

## Files

- `shell.qml` — thin wrapper that loads the real lock screen in greeter mode.
- `greetd-ipc.py` — greetd protocol bridge (PAM password + fingerprint).
- `start.sh` — Quickshell process + hyprlogin fallback.
- `start-greeter.sh` — greetd entry point setting `HYPRLAND_CONFIG`.
- `hyprland-greeter.lua` — minimal greeter compositor config.
- `config.json` — default user, session command and session environment.
