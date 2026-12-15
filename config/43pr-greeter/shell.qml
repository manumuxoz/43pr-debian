import Quickshell
import qs.modules.lock

// greetd greeter. This is deliberately a thin wrapper: it reuses the real
// lock screen (Lock.qml) in greeterMode, so the clock, wallpaper, profile
// picture, password dots and fingerprint status are exactly the ones shown by
// SUPER+SHIFT+TAB. Authentication goes through greetd-ipc.py instead of PAM.
ShellRoot {
    Lock {
        greeterMode: true
    }
}
