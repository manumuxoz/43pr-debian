-- ~/.config/hypr/keybinds.lua
-- Docs: https://wiki.hypr.land/Configuring/Basics/Binds/
--       https://wiki.hypr.land/Configuring/Basics/Dispatchers/

-- Defaults. Overrides come from state/binds.lua as kb_* (never reuse
-- terminal/browser — those globals are the program names from hyprland.lua).
local terminal_key      = "T"
local launcher_key      = "D"
local sidepanel_key     = "GRAVE"
local files_key         = "E"
local browser_key       = "B"
local close_key         = "Q"
local lock_key          = "SHIFT + Tab"
local power_key         = "SHIFT + E"
local settings_key      = "I"
local wallpapers_key    = "W"
local colorpicker_key   = "SHIFT + C"
local fullscreen_key    = "F"
local opacity_key       = "ALT + O"
local theme_key         = "SHIFT + D"
local todo_key          = "ALT + C"
local bar_key           = "SHIFT + W"
local clipboard_key     = "V"
local layout_key        = "X"
local float_key         = "Space"
local record_key        = "R"
local shot_key          = "Delete"
local shot_area_key     = "SHIFT + Delete"
local ocr_key           = "SHIFT + F12"
local mic_key           = "M"

do
    local f = os.getenv("HOME") .. "/.config/quickshell/state/binds.lua"
    local fh = io.open(f, "r")
    if fh then
        fh:close()
        local ok, err = pcall(dofile, f)
        if not ok then
            print("state/binds.lua failed: " .. tostring(err))
        else
            if kb_terminal      then terminal_key      = kb_terminal end
            if kb_launcher      then launcher_key      = kb_launcher end
            if kb_sidepanel     then sidepanel_key     = kb_sidepanel end
            if kb_files         then files_key         = kb_files end
            if kb_browser       then browser_key       = kb_browser end
            if kb_close         then close_key         = kb_close end
            if kb_lock          then lock_key          = kb_lock end
            if kb_power         then power_key         = kb_power end
            if kb_settings      then settings_key      = kb_settings end
            if kb_wallpapers    then wallpapers_key    = kb_wallpapers end
            if kb_colorpicker   then colorpicker_key   = kb_colorpicker end
            if kb_fullscreen    then fullscreen_key    = kb_fullscreen end
            if kb_opacity       then opacity_key       = kb_opacity end
            if kb_theme         then theme_key         = kb_theme end
            if kb_todo          then todo_key          = kb_todo end
            if kb_bar           then bar_key           = kb_bar end
            if kb_clipboard     then clipboard_key     = kb_clipboard end
            if kb_layout        then layout_key        = kb_layout end
            if kb_float         then float_key         = kb_float end
            if kb_record        then record_key        = kb_record end
            if kb_shot          then shot_key          = kb_shot end
            if kb_shot_area     then shot_area_key     = kb_shot_area end
            if kb_ocr           then ocr_key           = kb_ocr end
            if kb_mic           then mic_key           = kb_mic end
        end
    end
end

-- Symbols are not valid Hyprland key names, so map them to their xkb keysym
-- names. The settings GUI can emit them (e.g. "." for the theme bind), and an
-- unparsable key string otherwise aborts the rest of this file.
local keysym_names = {
    ["."] = "period",
    [","] = "comma",
    ["/"] = "slash",
    ["-"] = "minus",
    ["="] = "equal",
    [";"] = "semicolon",
    ["'"] = "apostrophe",
    ["`"] = "GRAVE",
    ["["] = "bracketleft",
    ["]"] = "bracketright",
    ["\\"] = "backslash",
}

local function normalize_key(value)
    local text = tostring(value or "")
    local whole = text:match("^%s*(.-)%s*$")
    if keysym_names[whole] then
        return keysym_names[whole]
    end

    local parts = {}
    for token in text:gmatch("[^+]+") do
        local trimmed = token:match("^%s*(.-)%s*$")
        if trimmed ~= "" then
            parts[#parts + 1] = keysym_names[trimmed] or trimmed
        end
    end
    if #parts == 0 then
        return whole
    end
    return table.concat(parts, " + ")
end

terminal_key      = normalize_key(terminal_key)
launcher_key      = normalize_key(launcher_key)
sidepanel_key     = normalize_key(sidepanel_key)
files_key         = normalize_key(files_key)
browser_key       = normalize_key(browser_key)
close_key         = normalize_key(close_key)
lock_key          = normalize_key(lock_key)
power_key         = normalize_key(power_key)
settings_key      = normalize_key(settings_key)
wallpapers_key    = normalize_key(wallpapers_key)
colorpicker_key   = normalize_key(colorpicker_key)
fullscreen_key    = normalize_key(fullscreen_key)
opacity_key       = normalize_key(opacity_key)
theme_key         = normalize_key(theme_key)
todo_key          = normalize_key(todo_key)
bar_key           = normalize_key(bar_key)
clipboard_key     = normalize_key(clipboard_key)
layout_key        = normalize_key(layout_key)
float_key         = normalize_key(float_key)
record_key        = normalize_key(record_key)
shot_key          = normalize_key(shot_key)
shot_area_key     = normalize_key(shot_area_key)
ocr_key           = normalize_key(ocr_key)
mic_key           = normalize_key(mic_key)

-- A single bad key string must not take the rest of the config down with it.
local function bind(keys, ...)
    local ok, err = pcall(hl.bind, keys, ...)
    if not ok then
        print("keybinds.lua: skipped bind '" .. tostring(keys) .. "': " .. tostring(err))
    end
end

local home = os.getenv("HOME")

bind(mainMod .. " + " .. terminal_key,      hl.dsp.exec_cmd(terminal))
bind(mainMod .. " + " .. launcher_key,      hl.dsp.exec_cmd("qs ipc call launcher apps"))
bind(mainMod .. " + " .. sidepanel_key,         hl.dsp.exec_cmd("qs ipc call sidepanel toggle"))
bind(mainMod .. " + " .. files_key,         hl.dsp.exec_cmd(fileManager))
bind(mainMod .. " + " .. browser_key,       hl.dsp.exec_cmd("python3 " .. home .. "/.config/hypr/scripts/default-browser.py"))
bind(mainMod .. " + " .. close_key,         hl.dsp.window.close())
bind(mainMod .. " + " .. lock_key,          hl.dsp.exec_cmd("qs ipc call lock lock"))
bind(mainMod .. " + " .. power_key,         hl.dsp.exec_cmd("qs ipc call powermenu toggle"))
bind(mainMod .. " + " .. settings_key,      hl.dsp.exec_cmd("qs ipc call settings toggle"))
bind(mainMod .. " + " .. wallpapers_key,    hl.dsp.exec_cmd(home .. "/.local/bin/wallpaper-picker.sh"))
bind(mainMod .. " + " .. colorpicker_key, hl.dsp.exec_cmd("qs ipc call colorpicker toggle"))
bind(mainMod .. " + " .. fullscreen_key,    hl.dsp.window.fullscreen({ mode = 0 }))
bind(mainMod .. " + " .. opacity_key,       hl.dsp.exec_cmd("qs ipc call launcher opacity"))
bind(mainMod .. " + " .. theme_key,         hl.dsp.exec_cmd("python3 " .. home .. "/.config/43pr/bin/theme.py toggle"))
bind(mainMod .. " + " .. todo_key,          hl.dsp.exec_cmd("qs ipc call todo toggle"))

bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

bind(mainMod .. " + " .. bar_key, hl.dsp.exec_cmd("qs ipc call bar toggle"))
bind(mainMod .. " + " .. clipboard_key, hl.dsp.exec_cmd("qs ipc call launcher clipboard"))

bind(shot_key, hl.dsp.exec_cmd([==[sh -c '
conf="$HOME/.config/quickshell/state/screenshot.conf"
[ -r "$conf" ] && . "$conf"
stamp="$(date +%F_%H-%M-%S).png"
if [ "${shot_full_save:-1}" = 1 ]; then
    dir="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/Capturas de pantalla"
    mkdir -p "$dir"
    file="$dir/$stamp"
else
    file="/tmp/shot-$stamp"
fi
grim "$file" || exit 1
if [ "${shot_full_clip:-1}" = 1 ]; then wl-copy --type image/png < "$file"; fi
qs ipc call screenshot notify "$file"
']==]))
bind(shot_area_key, hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/screenshot-area.sh"))

bind(ocr_key, hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/ocr-area.sh"))

-- Custom binds created in Settings > Keybinds (state/custom_binds.lua).
-- Keys are stored as full chords (SUPER only if it was held), so mainMod is not prepended.
do
    local f = home .. "/.config/quickshell/state/custom_binds.lua"
    local fh = io.open(f, "r")
    if fh then
        fh:close()
        local ok, custom = pcall(dofile, f)
        if not ok then
            print("state/custom_binds.lua failed: " .. tostring(custom))
        elseif type(custom) == "table" then
            for _, b in ipairs(custom) do
                if b.key and b.cmd then
                    bind(normalize_key(b.key), hl.dsp.exec_cmd(b.cmd))
                end
            end
        end
    end
end

bind(mainMod .. " + " .. layout_key, hl.dsp.exec_cmd("hyprctl switchxkblayout current next"))

-- Quickshell's pinned media/lyrics cards are real floating windows (see
-- rules.lua). They are desktop widgets, not regular application windows:
-- unfloating one tiles the card into a corner and desyncs the shell's own
-- pin state. Keep them floating; the card's pin button owns pin/unpin.
local desktop_float_titles = {
    mediaosd = true,
    lyricsosd = true,
}

local function is_desktop_float_window(w)
    return w ~= nil and desktop_float_titles[w.title] == true
end

local function center_floating_window(w)
    local mon = w.monitor or hl.get_active_monitor()
    if mon == nil then
        return
    end

    -- Hyprland reports monitor width/height in physical pixels, while window
    -- geometry and the resize/move dispatchers use layout units. On a
    -- fractional-scale output (eDP-1 at 1.75) using the physical size yielded
    -- a 70% box larger than the logical screen, so the window overflowed
    -- instead of sitting centred. Convert to logical units first.
    local scale = mon.scale or 1
    if scale <= 0 then
        scale = 1
    end
    local logical_w = math.floor(mon.width / scale + 0.5)
    local logical_h = math.floor(mon.height / scale + 0.5)

    local target_w = math.floor(logical_w * 0.7)
    local target_h = math.floor(logical_h * 0.7)
    hl.dispatch(hl.dsp.window.resize({ x = target_w, y = target_h, relative = false, window = w }))

    local mon_x = mon.x or 0
    local mon_y = mon.y or 0
    local target_x = mon_x + math.floor((logical_w - target_w) / 2)
    local target_y = mon_y + math.floor((logical_h - target_h) / 2)
    hl.dispatch(hl.dsp.window.move({ x = target_x, y = target_y, relative = false, window = w }))
end

bind(mainMod .. " + " .. float_key, function()
    local w = hl.get_active_window()
    if w == nil then
        return
    end

    -- Capture the starting state before dispatching: only a tiled -> floating
    -- transition should get the 70% centred geometry. Applying it after an
    -- unfloat moves a window that Hyprland has just tiled.
    local was_floating = w.floating

    if is_desktop_float_window(w) then
        if not was_floating then
            hl.dispatch(hl.dsp.window.float({ action = "set", window = w }))
        end
        return
    end

    hl.dispatch(hl.dsp.window.float({ action = "toggle", window = w }))

    if was_floating then
        return
    end

    -- The pre-toggle state is authoritative. Re-read only to make sure focus
    -- did not move to another window while the dispatcher ran; do not gate on
    -- now.floating, which a snapshot-style API could report stale.
    local now = hl.get_active_window()
    if now == nil or now.address ~= w.address then
        return
    end

    center_floating_window(now)
end)

bind(mainMod .. " + " .. record_key, hl.dsp.exec_cmd(home .. "/.local/bin/record-toggle.sh"))

local function zoomfunction(value)
    local zoomvalue = hl.get_config("cursor:zoom_factor")
    if (zoomvalue + value) > 1.5 then
        hl.config({ cursor = { zoom_factor = 1.5 } })
    elseif (zoomvalue + value) < 1.0 then
        hl.config({ cursor = { zoom_factor = 1.0 } })
    else
        hl.config({ cursor = { zoom_factor = zoomvalue + value } })
    end
end
bind(mainMod .. " + mouse_down", function() zoomfunction(-0.5) end, { repeating = true })
bind(mainMod .. " + mouse_up", function() zoomfunction(0.5) end, { repeating = true })
bind(mainMod .. " + code:82", function() zoomfunction(-0.3) end, { repeating = true })
bind(mainMod .. " + code:86", function() zoomfunction(0.3) end, { repeating = true })

bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl --class=backlight set 5%+"), { locked = true, repeating = true })
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl --class=backlight set 5%-"), { locked = true, repeating = true })

for i = 1, 10 do
    local key = i % 10
    bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

bind(mainMod .. " + SHIFT + ALT + E", hl.dsp.exit())

bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }))
bind(mainMod .. " + J", hl.dsp.focus({ direction = "down" }))
bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }))
bind(mainMod .. " + L", hl.dsp.focus({ direction = "right" }))

bind(mainMod .. " + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
bind(mainMod .. " + SHIFT + J", hl.dsp.window.move({ direction = "down" }))
bind(mainMod .. " + SHIFT + K", hl.dsp.window.move({ direction = "up" }))
bind(mainMod .. " + SHIFT + L", hl.dsp.window.move({ direction = "right" }))

bind(mainMod .. " + CTRL + H", hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true })
bind(mainMod .. " + CTRL + L", hl.dsp.window.resize({ x = 40, y = 0, relative = true }), { repeating = true })
bind(mainMod .. " + CTRL + K", hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true })
bind(mainMod .. " + CTRL + J", hl.dsp.window.resize({ x = 0, y = 40, relative = true }), { repeating = true })

bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

local mic_toggle_cmd = [==[sh -c '
wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
if wpctl get-volume @DEFAULT_AUDIO_SOURCE@ | grep -q MUTED; then m=true; else m=false; fi
qs ipc call mic state "$m"
']==]
bind(mainMod .. " + " .. mic_key, hl.dsp.exec_cmd(mic_toggle_cmd))
bind("XF86AudioMicMute", hl.dsp.exec_cmd(mic_toggle_cmd), { locked = true })

-- ══════════════════════════════════════════════════════════════════════════
-- Debian port / ASUS UX3402VA extras (kept when moving to the new shell)
-- ══════════════════════════════════════════════════════════════════════════

local move_all = require("move-all")

-- Scratchpad: SUPER+S toggles it; SUPER+SHIFT+S sends the active window.
bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("scratch"))

-- Fn+F11 on the ASUS emits XF86SelectiveScreenshot, and the firmware also emits
-- a synthetic Super+Shift+S macro. Mark it so the scratchpad bind ignores it.
local fn_f11_active = false
local fn_f11_timer = nil
local function mark_fn_f11()
    fn_f11_active = true
    if fn_f11_timer ~= nil then fn_f11_timer:set_enabled(false) end
    fn_f11_timer = hl.timer(function()
        fn_f11_active = false
        fn_f11_timer = nil
    end, { timeout = 300, type = "oneshot" })
end

bind("XF86SelectiveScreenshot", function()
    mark_fn_f11()
    hl.dispatch(hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/screenshot.sh area"))
end, { description = "Screenshot: select area", ignore_mods = true })

bind(mainMod .. " + SHIFT + S", function()
    hl.timer(function()
        if fn_f11_active then return end
        hl.dispatch(hl.dsp.window.move({ workspace = "special:scratch" }))
    end, { timeout = 80, type = "oneshot" })
end)

-- Bulk move: all windows on the current workspace to N (or scratchpad).
for i = 1, 10 do
    local key = i % 10
    bind(mainMod .. " + ALT + " .. key, function() move_all.move_all_windows_to(i) end,
            { description = "Send all windows to workspace " .. i })
end
bind(mainMod .. " + ALT + S", function() move_all.move_all_windows_to("special:scratch") end,
        { description = "Send all windows to the scratchpad" })

-- User extras that already existed on this machine.
bind(mainMod .. " + ALT + SHIFT + S", hl.dsp.exec_cmd("kitty --title spote spote"),
        { description = "Spote — TUI music player" })
bind(mainMod .. " + ALT + M", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/spotify.sh"),
        { description = "Spotify — desktop client" })
bind(mainMod .. " + ALT + R", hl.dsp.exec_cmd(home .. "/.local/bin/rem"),
        { description = "REM 1.2.2 — requirements editor" })
bind(mainMod .. " + ALT + E", hl.dsp.exec_cmd("kitty ranger"),
        { description = "Ranger (TUI) in kitty" })

-- Port widgets and utilities.
bind(mainMod .. " + C", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/camera.sh"),
        { description = "Camera preview (toggle)" })
bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("qs ipc call notifications toggle"),
        { description = "Notification panel" })
bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("qs ipc call todo toggle"),
        { description = "Notes / reminders" })
bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("qs ipc call mediaosd media"),
        { description = "Media panel" })
bind(mainMod .. " + O", hl.dsp.exec_cmd("pgrep -x wofi >/dev/null && pkill -x wofi || " .. home .. "/.config/hypr/scripts/opacity.sh"),
        { description = "Per-window opacity menu" })
bind(mainMod .. " + SHIFT + O", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/opacity.sh window-cycle"),
        { description = "Cycle active window opacity" })
bind(mainMod .. " + P", hl.dsp.exec_cmd("qs ipc call colorpicker toggle"),
        { description = "Color picker" })
bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/nightlight-toggle.sh"),
        { description = "Night light" })
bind(mainMod .. " + ALT + W", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/random-wallpaper.sh"),
        { description = "Random wallpaper (no recolor)" })

-- Navigation extras.
bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))
bind(mainMod .. " + ALT + Tab", hl.dsp.focus({ last = true }))
bind(mainMod .. " + CTRL + Delete", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/screenshot.sh annotate"),
        { description = "Screenshot: annotate area" })
bind(mainMod .. " + Delete", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/screenshot.sh area"),
        { description = "Screenshot: select area" })

-- ASUS/Logitech Function-row aliases (K235 via Nano receiver).
bind("XF86HomePage", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
bind("XF86Mail", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
bind("XF86Search", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
bind("XF86Calculator", hl.dsp.exec_cmd("brightnessctl --class=backlight set 5%-"), { locked = true, repeating = true })
bind("XF86Tools", hl.dsp.exec_cmd("brightnessctl --class=backlight set 5%+"), { locked = true, repeating = true })

-- Emergency GUI fallback: start the legacy Quickshell shell + Waybar.
bind(mainMod .. " + ALT + SHIFT + F12", hl.dsp.exec_cmd(home .. "/.local/bin/gui-switch.sh legacy"),
        { description = "Fallback: legacy Quickshell + Waybar" })
bind(mainMod .. " + ALT + SHIFT + F11", hl.dsp.exec_cmd(home .. "/.local/bin/gui-switch.sh new"),
        { description = "Start new Quickshell shell" })
