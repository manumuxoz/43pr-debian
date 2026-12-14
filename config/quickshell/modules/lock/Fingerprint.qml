import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// Non-visual fingerprint authentication for the session lock.
//
// It deliberately uses a *separate* PAM conversation from the password one:
// pam_fprintd is a serialized PAM module and its info messages must not be
// answered with the password field. The service named by `pamService` must
// contain only pam_fprintd (see prototype/pam.d/43pr-lock-fingerprint).
//
// The lock sets `armed: sessionLock.secure && !previewing && !unlocking`;
// success is emitted only when pam_authenticate() returns PAM_SUCCESS.
Item {
    id: fp
    visible: false
    width: 0
    height: 0

    // ---- configuration -------------------------------------------------
    property string pamDirectory: "/etc/pam.d"
    property string pamService: "43pr-lock-fingerprint"
    property string user: ""
    property bool ownUser: true          // fprintd Claim("") is caller-uid scoped
    property bool enabled: true
    property bool armed: false

    // A press-type sensor needs the finger lifted before the next claim.
    // 1.2 s is longer than hyprlock's 750 ms default and much safer than the
    // 250 ms retry loops reported against Quickshell locks.
    property int retryDelayMs: 1200
    // pam_fprintd itself owns the 8-15 s verify window. This timer only
    // catches a claim that never reaches the reader (fprintd busy/restarting).
    property int reachTimeoutMs: 5000
    property int backoffBaseMs: 3000
    property int backoffMaxMs: 60000

    // ---- state ---------------------------------------------------------
    property bool attempting: false
    property bool reachedDevice: false
    property bool failed: false
    property bool suspended: false
    property bool reachTimedOut: false
    property int errorStreak: 0
    property string message: ""
    property string lastError: ""

    readonly property bool busy: attempting
    readonly property bool available: pamFile.available
    readonly property bool ready: enabled && ownUser && armed && available && user !== ""
    readonly property bool showStatus: armed && enabled && ownUser

    signal unlocked()

    // ---- control -------------------------------------------------------
    function canStart() {
        return ready && !attempting && !suspended && !pam.active
    }

    function start(manual) {
        if (manual === true) {
            suspended = false
            errorStreak = 0
            failed = false
            lastError = ""
        }
        if (!canStart()) return false

        attempting = true
        reachedDevice = false
        reachTimedOut = false
        failed = false
        message = "Touch the fingerprint sensor"

        if (!pam.start()) {
            lastError = "PAM start failed"
            finish(PamResult.Error)
            return false
        }
        reachTimer.restart()
        return true
    }

    function finish(result) {
        if (!attempting) return
        attempting = false
        reachTimer.stop()

        if (result === PamResult.Success) {
            failed = false
            message = "Fingerprint accepted"
            unlocked()
            return
        }

        failed = true
        if (result === PamResult.MaxTries) {
            message = "Fingerprint attempts exhausted - use password"
            suspended = true
            return
        } else if (result === PamResult.Failed) {
            message = "Fingerprint did not match - try again"
        } else if (reachTimedOut) {
            message = "Fingerprint reader did not respond - try again"
        } else if (!reachedDevice) {
            message = "Fingerprint reader unavailable - use password"
        } else {
            message = "Fingerprint timed out - try again"
        }

        if (result === PamResult.Error) {
            errorStreak += 1
            retryTimer.interval = Math.min(
                backoffMaxMs,
                backoffBaseMs * Math.pow(2, Math.min(errorStreak - 1, 5)))
        } else {
            errorStreak = 0
            retryTimer.interval = retryDelayMs
        }
        retryTimer.restart()
    }

    // Silent cancellation is used on unlock/destruction. The interactive
    // button uses cancel(false), which also stops automatic retries.
    function cancel(silent) {
        retryTimer.stop()
        reachTimer.stop()
        if (pam.active) pam.abort()
        attempting = false
        reachedDevice = false
        if (silent !== true) {
            suspended = true
            failed = false
            message = "Fingerprint paused - click to retry"
        }
    }

    function reset() {
        cancel(true)
        suspended = false
        errorStreak = 0
        failed = false
        lastError = ""
        message = ""
    }

    function retryNow() {
        suspended = false
        errorStreak = 0
        failed = false
        lastError = ""
        if (ready) start(true)
        else if (pamFile.checked && !available) message = "Fingerprint service not installed"
        else if (!ownUser) message = "Fingerprint is only available for the current user"
    }

    // ---- PAM -----------------------------------------------------------
    PamContext {
        id: pam
        configDirectory: fp.pamDirectory
        config: fp.pamService
        user: fp.user

        onPamMessage: {
            if (!fp.attempting) return
            if (!pam.messageIsError) {
                fp.reachedDevice = true
                reachTimer.stop()
            }
            if (pam.message !== "") fp.message = pam.message
        }

        onCompleted: result => fp.finish(result)

        onError: error => {
            fp.lastError = PamError.toString(error)
            fp.finish(PamResult.Error)
        }
    }

    FileView {
        id: pamFile
        path: fp.pamDirectory + "/" + fp.pamService
        printErrors: false
        watchChanges: true
        property bool available: false
        property bool checked: false

        onLoaded: {
            available = true
            checked = true
            if (fp.armed) Qt.callLater(function() { fp.start(false) })
        }
        onLoadFailed: {
            available = false
            checked = true
            if (fp.armed) fp.message = "Fingerprint service not installed"
        }
    }

    Timer {
        id: retryTimer
        repeat: false
        onTriggered: fp.start(false)
    }

    Timer {
        id: reachTimer
        interval: fp.reachTimeoutMs
        repeat: false
        onTriggered: {
            if (!fp.attempting) return
            fp.reachTimedOut = true
            if (pam.active) pam.abort()
            fp.finish(PamResult.Error)
        }
    }

    // ---- lifecycle -----------------------------------------------------
    onArmedChanged: Qt.callLater(function() {
        if (!fp.armed) {
            fp.reset()
            return
        }
        if (!fp.available) {
            if (pamFile.checked) fp.message = "Fingerprint service not installed"
            return
        }
        fp.start(false)
    })

    onOwnUserChanged: Qt.callLater(function() {
        if (!fp.ownUser) fp.cancel(true)
        else if (fp.armed) fp.start(false)
    })

    onUserChanged: Qt.callLater(function() {
        fp.cancel(true)
        if (fp.armed) fp.start(false)
    })

    onEnabledChanged: Qt.callLater(function() {
        if (!fp.enabled) fp.cancel(true)
        else if (fp.armed) fp.start(false)
    })

    Component.onDestruction: fp.cancel(true)
}
