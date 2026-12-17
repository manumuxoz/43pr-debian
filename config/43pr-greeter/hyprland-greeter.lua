-- Minimal Hyprland session for the Quickshell greeter (greetd, user _greetd).
-- Installed as /etc/43pr-greeter/hyprland-greeter.lua
hl.on("hyprland.start", function()
    hl.exec_cmd("/etc/43pr-greeter/start.sh")
end)

-- Match the user's current outputs (eDP-1 laptop at 1.75 and HDMI-A-1 at 1.0)
-- so LockView's ui factor, DPR and gaps_out margins are identical to the
-- normal lock on each screen.
hl.monitor({
    output   = "eDP-1",
    mode     = "preferred",
    position = "0x0",
    scale    = 1.75,
})
hl.monitor({
    output   = "HDMI-A-1",
    mode     = "preferred",
    position = "1646x0",
    scale    = 1,
})

hl.config({
    general = {
        -- Tiled-window gaps for the greeter compositor. The background is
        -- full-bleed: Lock.qml ignores gaps_out for the wallpaper.
        gaps_out = { top = 3, right = 8, bottom = 8, left = 8 },
    },
    input = {
        kb_layout = "es",
    },
    misc = {
        disable_hyprland_logo     = true,
        disable_splash_rendering  = true,
    },
})
