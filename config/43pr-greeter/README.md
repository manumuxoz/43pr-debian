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
                 └─ greetd-ipc.py  <->  $GREETD_SOCK
```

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
Quickshell cannot start. The footer's "Login clásico" sends a `fallback`
command to the IPC helper, which stops `qs`; `start.sh` then runs `hyprlogin`
in the same greeter compositor. Quickshell 0.3.2 ignores `Qt.exit`/`Qt.quit`,
so the helper terminates its parent process instead. If the greeter ever
fails, switch to a TTY and restore the backup printed by `install.sh`:

```sh
sudo cp /etc/greetd/config.toml.43pr-backup-YYYYMMDD-HHMMSS /etc/greetd/config.toml
sudo systemctl restart greetd
```

## Files

- `shell.qml` — full-screen clock, user, password and fingerprint UI.
- `greetd-ipc.py` — greetd protocol bridge.
- `start.sh` — Quickshell process + hyprlogin fallback.
- `start-greeter.sh` — greetd entry point setting `HYPRLAND_CONFIG`.
- `hyprland-greeter.lua` — minimal greeter compositor config.
- `config.json` — default user, session command and session environment.
