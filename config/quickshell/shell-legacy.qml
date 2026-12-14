import Quickshell

// config/quickshell/shell.qml
// Entry point. Quickshell always loads this file first.
// Everything visible lives in its own component file next to this one;
// this file just mounts them under one ShellRoot.

ShellRoot {
    LegacyVolumeOsd {}
    LegacyBrightnessOsd {}
    LegacyScreenshotOsd {}
    LegacyRecorderOSD {}
    LegacyNotifications {}
    LegacySettingsWindow {}
    PowerAgent {}
    NotepadWindow {}
    LegacyTodo {}
    LegacyPowerMenu {}
    SettingsCornerTrigger {}
}
