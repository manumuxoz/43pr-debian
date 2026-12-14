//@ pragma UseQApplication
import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
import qs.modules.colorpicker
import qs.services
import qs.modules.bar
import qs.modules.launcher
import qs.modules.lock
import qs.modules.notes
import qs.modules.powermenu
import qs.modules.settings
import qs.modules.sidepanel

// New 43PR Quickshell shell, ported to Debian.
// Legacy flat-QML shell is kept in shell-legacy.qml and can be started with
//   qs -p ~/.config/quickshell/shell-legacy.qml
// if the new shell ever needs to be bypassed.
ShellRoot {
    Component.onCompleted: LookService.start()


    // Upstream surfaces
    VolumeOsd {}
    MediaOsd {}
    LyricsOsd {}
    SystemOsd {}
    SettingsWindow {}
    RecorderOSD {}
    PowerMenu {}
    Bar { edge: "top" }
    Bar { edge: "right" }
    Bar { edge: "bottom" }
    Bar { edge: "left" }
    SidePanel {}
    Todo {}
    Notifications {}
    ColorPicker {}
    DisplayGuard {}
    LockHost {}
    CursorTrail {}
    AppLauncher {}

    // Port-only extra; not part of the upstream Settings panel.
    NotepadWindow {}
}
