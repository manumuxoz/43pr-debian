-- Minimal Hyprland session for the Quickshell greeter (greetd, user _greetd).
-- Installed as /etc/43pr-greeter/hyprland-greeter.lua
hl.on("hyprland.start", function()
    hl.exec_cmd("/etc/43pr-greeter/start.sh")
end)

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    -- Same scale as the installed eDP-1 session, so LockView's ui factor and
    -- the background margins match the normal lock exactly.
    scale    = 1.75,
})

hl.config({
    general = {
        -- Same outer gaps as ~/.config/hypr/look.lua; the greeter background
        -- and the normal lock both inset by these margins.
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
