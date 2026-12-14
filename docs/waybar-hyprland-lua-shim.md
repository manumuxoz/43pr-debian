# Waybar ↔ Hyprland Lua dispatchers (IPC shim)

> **Status (2026-12-14):** the active desktop is the upstream Quickshell shell.
> Waybar is **not autostarted** by it and `SUPER+SHIFT+W` toggles the
> Quickshell bar (`qs ipc call bar toggle`), not Waybar. This shim is only
> used by the legacy fallback, which
> `~/.local/bin/gui-switch.sh legacy` starts (the legacy QML shell plus Waybar
> through `waybar-start.sh`).

## The problem

- Debian 13 ships **Waybar 0.12.0**.
- Hyprland 0.55 replaced the hyprlang config with a **Lua API** and expects
  dispatchers such as `hl.dsp.focus{ workspace = "2" }` instead of the legacy
  strings.
- Old Waybar sends legacy commands over the Hyprland IPC socket:
  `dispatch workspace N`, `dispatch focusworkspaceoncurrentmonitor N`,
  `dispatch togglespecialworkspace …`. On Hyprland 0.55 those fail (or only
  partially work), so clicking workspaces in the bar does nothing.

The fix exists upstream (Waybar PRs **#5013** and **#5231**) but it is **not
included in any released version** as of October 2026, including 0.15.0.
So on trixie the bridge is done here.

## The solution: `hyprland/scripts/waybar-ipc-shim.py`

The shim is a small fake Hyprland instance:

1. It creates `$XDG_RUNTIME_DIR/hypr/waybar-lua-shim/` with the two Hyprland
   sockets (`.socket.sock` and `.socket2.sock`).
2. `waybar-start.sh` launches Waybar with
   `HYPRLAND_INSTANCE_SIGNATURE=waybar-lua-shim`, so Waybar believes it is
   talking to Hyprland. The `~/.local/bin/waybar` launcher delegates manual
   `waybar` invocations to the same script.
3. Requests are received on the fake socket:
   - Legacy dispatches (`dispatch workspace 2`,
     `dispatch focusworkspaceoncurrentmonitor 2`,
     `dispatch togglespecialworkspace …`) are **translated** to the Lua
     equivalents executed with `hyprctl eval`:
     `hl.dsp.focus{ workspace = "2" }`,
     `hl.dsp.focus{ workspace = "2", on_current_monitor = true }`,
     `hl.dsp.workspace.toggle_special(...)`.
   - Anything else (`j/…` queries, raw messages) is passed through to the real
     Hyprland instance.
4. Events from the real `.socket2.sock` are forwarded to Waybar, so the
   workspace list updates live.

`waybar-start.sh` is the wrapper used by `gui-switch.sh legacy` (and by the
`~/.local/bin/waybar` launcher); it starts the shim in the background and
prints a warning (without killing the session) if the shim fails to start. The
active Quickshell shell does not call it.

## Usage

- **Legacy fallback only.** `~/.local/bin/gui-switch.sh legacy` stops the
  Quickshell shell and starts the legacy QML shell plus Waybar through
  `waybar-start.sh`; `gui-switch.sh new` stops Waybar and returns to the active
  shell. Nothing else autostarts Waybar.
- In the active shell, `SUPER+SHIFT+W` toggles the Quickshell bar; it does not
  launch or hide Waybar.
- `~/.local/bin/waybar` is a launcher that sends manual `waybar` invocations
  through `waybar-start.sh` while a Hyprland Lua session is active, so a bar
  started from a terminal in the legacy session also gets working workspace
  clicks. To debug without the bridge, run `WAYBAR_NO_SHIM=1 waybar`.
- Test the translation manually:

  ```sh
  python3 ~/.config/hypr/scripts/waybar-ipc-shim.py --translate "dispatch workspace 2"
  ```

- Log file: `$XDG_RUNTIME_DIR/waybar-ipc-shim.log`
- Debug: run `waybar-start.sh` from a terminal and watch the log.

## When to remove the shim

When a Waybar release with the Lua-dispatch support reaches Debian, drop the
shim invocation from `waybar-start.sh` (used by `gui-switch.sh legacy`), remove
`~/.local/bin/waybar` (it only exists for this bridge), and launch `waybar`
directly (the config itself needs no changes). The shim is self-contained, so
deleting it is safe.

## Notes

- `hyprctl instances` will list `waybar-lua-shim` as an extra instance while
  the legacy fallback is running; that is expected. The active shell never
  starts it.
- The shim only translates the three dispatch families Waybar needs; it is not a
  general-purpose Hyprland proxy.
- In the legacy fallback, start Waybar through `waybar-start.sh` (or the
  `~/.local/bin/waybar` launcher). A plain `/usr/bin/waybar` started inside the
  session talks to the real instance and its workspace clicks fail again on
  Hyprland 0.55.
