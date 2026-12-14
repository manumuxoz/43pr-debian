-- Docs: https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- To check class name, open the app and run: hyprctl clients

-- Global opacity. New Quickshell writes state/opacity.lua; the legacy port
-- script wrote ~/.local/state/hypr/opacity.lua. Read either, default 1.0.
local opacity_file = os.getenv("HOME") .. "/.config/quickshell/state/opacity.lua"
local legacy_state = os.getenv("XDG_STATE_HOME")
if legacy_state == nil or legacy_state == "" then
    legacy_state = os.getenv("HOME") .. "/.local/state"
end
local legacy_opacity_file = legacy_state .. "/hypr/opacity.lua"

local global_opacity = "1.0"
local ok_new, new_opacity = pcall(dofile, opacity_file)
if ok_new and type(new_opacity) == "string" and new_opacity:match("^%d+%.?%d*$") then
    global_opacity = new_opacity
else
    local ok_old, old_opacity = pcall(dofile, legacy_opacity_file)
    if ok_old and type(old_opacity) == "string" and old_opacity:match("^%d+%.?%d*$") then
        global_opacity = old_opacity
    end
end

hl.window_rule({
    match = { class = ".*" },
    opacity = global_opacity .. " override",
})

hl.window_rule({
    match = { class = ".*", fullscreen = true },
    opacity = "1.0 override",
})

-- Quickshell pinned media/lyrics windows (floating real windows).
hl.window_rule({
    name = "mediaosd-window",
    match = { title = "^mediaosd$" },
    float = true,
    opacity = "1.0 override",
    no_initial_focus = true,
    no_shadow = true,
    border_size = 0,
})
hl.window_rule({
    name = "lyricsosd-window",
    match = { title = "^lyricsosd$" },
    float = true,
    opacity = "1.0 override",
    no_initial_focus = true,
    no_shadow = true,
    border_size = 0,
})

-- Quickshell layer surfaces: bar, panels, launcher, OSDs, settings, pickers.
hl.layer_rule({
    match = { namespace = "^(quickshell|quickshell-bar.*|bar|bar-top|bar-right|bar-bottom|bar-left|sidepanel|launcher|settings|notifications|powermenu|powermenu-settings|mediaosd|mediaosd-settings|recorder-osd|todo|wheel|colorpicker|colorpicker-editor|lyricsosd|wallpaper-picker)$" },
    blur = true,
    ignore_alpha = 0.01,
})
hl.layer_rule({
    match = { namespace = "wallpaper-picker" },
    blur = true,
    ignore_alpha = 0.95,
})

-- Legacy fallback shell / Waybar / wofi (only used if the new shell is stopped)
hl.layer_rule({
    match = { namespace = "^(waybar|wofi|notifications)$" },
    blur = true,
    ignore_alpha = 0.15,
})

-- Windows
hl.window_rule({
    match = { class = "kitty" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "file-picker-float",
    match = { class = "^(xdg-desktop-portal-gtk)$" },
    float = true,
    center = true,
    size = "900 600",
})

hl.window_rule({
    name = "float-pavucontrol",
    match = { class = "^(pavucontrol)$" },
    float = true,
})

hl.window_rule({
    name = "float-nm-connection-editor",
    match = { class = "^(nm-connection-editor)$" },
    float = true,
})

hl.window_rule({
    name = "float-blueman-manager",
    match = { class = "^(blueman-manager)$" },
    float = true,
})

hl.window_rule({
    name = "float-open-file",
    match = { title = "^(Open File)$" },
    float = true,
})

hl.window_rule({
    name = "float-save-file",
    match = { title = "^(Save File)$" },
    float = true,
})

-- Portal dialogs must follow the active workspace (Debian 0.55 token workaround).
hl.window_rule({
    name = "portal-dialogs-active-workspace",
    match = { class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-gnome|xdg-desktop-portal-kde)$" },
    workspace = "unset",
})

-- Thunar modal/aux windows; the main window stays tiled.
hl.window_rule({
    name = "float-thunar-modal-dialogs",
    match = { class = "^(thunar|Thunar|org\\.xfce\\.Thunar)$", modal = true },
    float = true,
    center = true,
})
hl.window_rule({
    name = "float-thunar-aux-windows",
    match = { class = "^(thunar|Thunar|org\\.xfce\\.Thunar)$", title = "negative:.* - Thunar$" },
    float = true,
    center = true,
})

hl.window_rule({
    name = "float-virtualbox",
    match = { class = "^(VirtualBox Machine)$" },
    float = true,
})

-- Camera preview (scripts/camera.sh, SUPER+C).
hl.window_rule({
    name = "float-camera",
    match = { class = "^(mpv)$", title = "^(Camara)$" },
    float = true,
    size = "960 540",
    center = true,
})

-- Firefox picture-in-picture.
hl.window_rule({
    name = "float-firefox-pip",
    match = { class = "^(firefox)$", title = "^Picture-in-Picture$" },
    float = true,
    pin = true,
    size = "480 270",
    move = "monitor_w-500 20",
})
