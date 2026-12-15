-- Minimal Hyprland session for the Quickshell greeter (greetd, user _greetd).
-- Installed as /etc/43pr-greeter/hyprland-greeter.lua
hl.on("hyprland.start", function()
    hl.exec_cmd("/etc/43pr-greeter/start.sh")
end)

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

hl.config({
    input = {
        kb_layout = "es",
    },
    misc = {
        disable_hyprland_logo     = true,
        disable_splash_rendering  = true,
    },
})
