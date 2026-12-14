-- ~/.config/hypr/hyprland.lua
-- Docs: https://wiki.hypr.land/Configuring/Start/
-- Debian 13 port + upstream 43PR Quickshell shell.
-- Hardware/workarounds from the Debian port are kept; the legacy Waybar
-- autostart is replaced by Quickshell. shell-legacy.qml remains available.

---- MY PROGRAMS ----

mainMod    = "SUPER"
terminal   = "kitty"
menu       = "wofi --show drun"       -- kept for legacy scripts/fallback
fileManager = "thunar"
browser    = "firefox"

-- Optional overrides written by the new Settings (mainMod / browser).
-- Must load before keybinds.lua.
do
    local f = os.getenv("HOME") .. "/.config/quickshell/state/prefs.lua"
    local fh = io.open(f, "r")
    if fh then
        fh:close()
        local ok, err = pcall(dofile, f)
        if not ok then print("state/prefs.lua failed: " .. tostring(err)) end
    end
end

---- AUTOSTART ----

hl.on("hyprland.start", function()
    -- Debian/start-hyprland: propagate the Wayland environment to the systemd
    -- user manager, but strip Hyprland's single-use workspace tokens first.
    hl.exec_cmd("systemctl --user unset-environment HL_INITIAL_WORKSPACE_TOKEN HL_EXEC_RULE_TOKEN 2>/dev/null || true; "
        .. "unset HL_INITIAL_WORKSPACE_TOKEN HL_EXEC_RULE_TOKEN; "
        .. "dbus-update-activation-environment --systemd --all")

    -- Notifications are owned by the Quickshell SidePanel (new) or the legacy
    -- Notifications component (fallback); dunst is not started.
    hl.exec_cmd("nm-applet")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- Debian: hyprpolkitagent is masked; use the KDE agent installed by the port.
    hl.exec_cmd("/usr/lib/x86_64-linux-gnu/libexec/polkit-kde-authentication-agent-1")

    -- Night light and idle are started manually because start-hyprland never
    -- activates graphical-session.target.
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/nightlight-toggle.sh --restore")
    hl.exec_cmd("hypridle")

    -- Wallpaper backend: real awww daemon when available, else the swaybg shim.
    hl.exec_cmd("sh -c 'command -v awww-daemon >/dev/null 2>&1 && awww-daemon >/dev/null 2>&1 || true'")
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/wallpaper-restore.sh")
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/live-wallpaper-pause.sh")

    -- New Quickshell shell. Kill helper children left by a previous instance
    -- (playerctl --follow leaks on restart) before starting. QSG_RENDER_LOOP=basic
    -- keeps the port's lower power use; remove it if animations look choppy.
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/qs-cleanup.sh")
    hl.exec_cmd("sleep 2 && QS_ICON_THEME=Papirus QSG_RENDER_LOOP=basic qs")
end)

---- ENVIRONMENT VARIABLES ----

hl.env("XCURSOR_SIZE", "20")
hl.env("HYPRCURSOR_SIZE", "20")
hl.env("XCURSOR_THEME", "default")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("TERMINAL", "kitty")
hl.env("BROWSER", "python3 " .. os.getenv("HOME") .. "/.config/hypr/scripts/default-browser.py")

-- Xwayland native resolution on eDP-1 (scale 1.75).
hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
})

---- INPUT ----

hl.config({
    input = {
        kb_layout = "es",
        follow_mouse = 1,
        sensitivity = 0.5,
        touchpad = {
            natural_scroll = false,
            tap_to_click = true,
        },
    },
})

-- ASUS UX3402VA touchpad.
hl.device({
    name = "asue140d:00-04f3:31b9-touchpad",
    disable_while_typing = true,
    scroll_factor = 1.0,
})

-- Load device overrides written by Settings > Input (if any).
do
    local f = os.getenv("HOME") .. "/.config/quickshell/state/devices.lua"
    if io.open(f, "r") then
        local ok, err = pcall(dofile, f)
        if not ok then print("state/devices.lua failed: " .. tostring(err)) end
    end
end

-- Three-finger horizontal swipe switches workspaces.
hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})

---- LAYOUT / MISC ----

hl.config({ dwindle = { preserve_split = true } })
hl.config({ master = { new_status = "master" } })

hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        allow_session_lock_restore = true,
        -- 0.55.2 injects a long-lived workspace token; disabling tracking keeps
        -- portal/polkit dialogs on the active workspace.
        initial_workspace_tracking = 0,
    },
})

hl.config({ debug = { disable_scale_checks = 1 } })

---- SPLIT-OUT FILES ----

require("monitors")
require("keybinds")
require("look")
do
    local f = os.getenv("HOME") .. "/.config/quickshell/state/look.lua"
    local fh = io.open(f, "r")
    if fh then
        fh:close()
        local ok, err = pcall(dofile, f)
        if not ok then print("state/look.lua failed: " .. tostring(err)) end
    end
end
-- Border colours generated by Quickshell Theme/Appearance.
do
    local f = os.getenv("HOME") .. "/.config/quickshell/state/border.lua"
    local fh = io.open(f, "r")
    if fh then
        fh:close()
        local ok, err = pcall(dofile, f)
        if not ok then print("state/border.lua failed: " .. tostring(err)) end
    end
end
require("rules")

-- Monitor reconciliation on start/hotplug (Debian port feature).
local monitors_ready = false
local function reconcile_monitors(delay)
    if not monitors_ready then return end
    hl.exec_cmd("sleep " .. delay .. "; " .. os.getenv("HOME")
        .. "/.config/hypr/scripts/monitor-ctl.sh reconcile --quiet")
end
hl.on("hyprland.start", function()
    monitors_ready = true
    reconcile_monitors(1)
end)
hl.on("monitor.added", function(_) reconcile_monitors(1.2) end)
hl.on("monitor.removed", function(_) reconcile_monitors(1.2) end)

-- HyprMod managed settings (kept from the port).
require("hyprland-gui")
