import Quickshell

// config/quickshell/shell-legacy.qml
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
    LegacyTodo {}
    LegacyPowerMenu {}
}
