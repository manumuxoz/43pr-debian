import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// Quickshell greeter for greetd. It runs inside the minimal Hyprland greeter
// compositor started by greetd; authentication is delegated to greetd (and its
// PAM stack, including pam_fprintd) through greetd-ipc.py.
PanelWindow {
    id: root

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "43pr-greeter"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    readonly property real ui: screen ? screen.height / 1080 : 1
    readonly property string fontFamily: "JetBrains Mono"
    readonly property color textColor: "#f2f2f2"
    readonly property color dimColor: "#b8b8b8"
    readonly property color accent: "#ffffff"
    readonly property color danger: "#ff4d6d"

    property string username: "manu"
    property string password: ""
    property string pendingPassword: ""
    property string status: "ready"     // ready | prompt | info | validating | error | starting
    property string prompt: "Contraseña"
    property string info: ""
    property string error: ""
    property bool editUser: false
    property bool passwordVisible: false

    function send(message) {
        if (ipc.running)
            ipc.write(JSON.stringify(message) + "\n")
    }

    function clearPassword() {
        passwordInput.text = ""
        password = ""
    }

    // The classic hyprlogin greeter cannot be started from QML by exiting
    // Quickshell: Qt.exit/Qt.quit have no receivers in 0.3.2. Ask the IPC
    // helper to terminate qs; start.sh then execs hyprlogin.
    function classicLogin() {
        if (status === "starting") return
        status = "starting"
        info = "Abriendo login clásico…"
        error = ""
        send({ "cmd": "fallback" })
    }

    function startLogin() {
        if (username.trim() === "") {
            error = "Escribe un usuario"
            return
        }
        username = username.trim()
        // Keep a password typed before starting so it answers the PAM secret
        // prompt if fingerprint does not match; clear the visible field now.
        pendingPassword = password
        clearPassword()
        error = ""
        status = "validating"
        send({ "cmd": "start", "username": username })
    }

    function submit() {
        if (status === "validating" || status === "starting")
            return
        if (status === "prompt" || status === "info") {
            // During "info" PAM is trying the fingerprint; an entered password
            // waits for the secret prompt that follows a failed/timeout scan.
            if (status === "info" && password === "") return
            const value = password
            clearPassword()
            pendingPassword = ""
            send({ "cmd": "respond", "value": value })
            status = "validating"
            return
        }
        startLogin()
    }

    function handleLine(line) {
        var message
        try { message = JSON.parse(line) } catch (e) { return }
        switch (message.event) {
        case "ready":
            if (message.user) username = message.user
            status = "ready"
            pendingPassword = ""
            passwordInput.forceActiveFocus()
            break
        case "prompt":
            prompt = message.text || "Contraseña"
            info = ""
            error = ""
            clearPassword()
            if (pendingPassword !== "") {
                const value = pendingPassword
                pendingPassword = ""
                status = "validating"
                send({ "cmd": "respond", "value": value })
            } else {
                status = "prompt"
                passwordInput.forceActiveFocus()
            }
            break
        case "info":
            status = "info"
            info = message.text || "Autenticando…"
            error = ""
            passwordInput.forceActiveFocus()
            break
        case "validating":
            status = "validating"
            break
        case "error":
            status = "error"
            error = message.message || "La autenticación ha fallado"
            pendingPassword = ""
            clearPassword()
            passwordInput.forceActiveFocus()
            break
        case "started":
            status = "starting"
            info = message.message || "Iniciando sesión"
            error = ""
            pendingPassword = ""
            clearPassword()
            break
        case "fallback":
            status = "starting"
            info = message.message || "Abriendo login clásico…"
            error = ""
            clearPassword()
            break
        }
    }

    // Config is optional; the helper also sends the user in its ready event.
    FileView {
        path: "/etc/43pr-greeter/config.json"
        printErrors: false
        onLoaded: {
            try {
                var cfg = JSON.parse(text())
                if (typeof cfg.default_user === "string" && cfg.default_user !== "")
                    root.username = cfg.default_user
            } catch (e) {}
        }
    }

    Process {
        id: ipc
        command: ["/usr/bin/python3", "/etc/43pr-greeter/greetd-ipc.py"]
        stdinEnabled: true
        running: true
        stdout: SplitParser {
            onRead: line => root.handleLine(line)
        }
        stderr: SplitParser {
            onRead: line => console.warn("43pr-greeter:", line)
        }
        onExited: (exitCode, exitStatus) => {
            if (root.status !== "starting")
                root.error = "El servicio de login se ha detenido"
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // ---- background ---------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        color: "#080808"
    }
    Image {
        anchors.fill: parent
        source: "file:///var/lib/hyprlogin/wallpaper.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        visible: status === Image.Ready
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.42)
    }

    // ---- clock --------------------------------------------------------------
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 90 * root.ui
        spacing: 2 * root.ui

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: root.textColor
            font.family: root.fontFamily
            font.pixelSize: 64 * root.ui
            font.bold: true
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM yyyy")
            color: root.dimColor
            font.family: root.fontFamily
            font.pixelSize: 15 * root.ui
            font.letterSpacing: 1.2 * root.ui
        }
    }

    // ---- login card ---------------------------------------------------------
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 420 * root.ui
        height: content.implicitHeight + 56 * root.ui
        radius: 26 * root.ui
        color: Qt.rgba(0.025, 0.025, 0.025, 0.92)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)

        Column {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 28 * root.ui
            spacing: 14 * root.ui

            RowLayout {
                width: parent.width
                spacing: 8 * root.ui

                Text {
                    text: "43PR"
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: 13 * root.ui
                    font.bold: true
                    font.letterSpacing: 3 * root.ui
                    Layout.alignment: Qt.AlignVCenter
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "HYPRLAND"
                    color: root.dimColor
                    font.family: root.fontFamily
                    font.pixelSize: 11 * root.ui
                    font.letterSpacing: 1.5 * root.ui
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.10) }

            // user
            Item {
                width: parent.width
                height: userRow.implicitHeight

                Row {
                    id: userRow
                    width: parent.width
                    spacing: 10 * root.ui

                    Rectangle {
                        width: 34 * root.ui; height: 34 * root.ui
                        radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)
                        Text {
                            anchors.centerIn: parent
                            text: root.username.slice(0, 1).toUpperCase()
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 14 * root.ui
                            font.bold: true
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1 * root.ui
                        Text {
                            text: "USUARIO"
                            color: root.dimColor
                            font.family: root.fontFamily
                            font.pixelSize: 9 * root.ui
                            font.letterSpacing: 1.4 * root.ui
                        }
                        Text {
                            visible: !root.editUser
                            text: root.username
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 14 * root.ui
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.editUser = true
                                    userInput.text = root.username
                                    userInput.forceActiveFocus()
                                }
                            }
                        }
                        TextInput {
                            id: userInput
                            visible: root.editUser
                            width: 240 * root.ui
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 14 * root.ui
                            selectionColor: Qt.rgba(1, 1, 1, 0.25)
                            onAccepted: {
                                root.username = text
                                root.editUser = false
                                root.startLogin()
                            }
                            Keys.onEscapePressed: {
                                root.editUser = false
                                passwordInput.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            // status / prompt
            Text {
                width: parent.width
                text: root.status === "info" ? root.info
                    : root.status === "validating" ? "Validando…"
                    : root.status === "starting" ? (root.info || "Iniciando sesión…")
                    : root.status === "error" ? root.error
                    : root.prompt
                color: root.status === "error" ? root.danger : root.dimColor
                font.family: root.fontFamily
                font.pixelSize: 12 * root.ui
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }

            // password field
            Rectangle {
                width: parent.width
                height: 42 * root.ui
                radius: 11 * root.ui
                color: Qt.rgba(1, 1, 1, 0.045)
                border.width: 1
                border.color: passwordInput.activeFocus ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.14)

                TextInput {
                    id: passwordInput
                    anchors.fill: parent
                    anchors.leftMargin: 14 * root.ui
                    anchors.rightMargin: 42 * root.ui
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 14 * root.ui
                    echoMode: root.passwordVisible ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    selectionColor: Qt.rgba(1, 1, 1, 0.25)
                    enabled: root.status !== "validating" && root.status !== "starting"
                    onTextChanged: root.password = text
                    onAccepted: root.submit()
                    Keys.onEscapePressed: root.clearPassword()
                }
                Text {
                    anchors.centerIn: parent
                    visible: passwordInput.text === "" && !passwordInput.activeFocus
                    text: root.status === "info" ? "Huella o contraseña" : "Contraseña"
                    color: Qt.rgba(1, 1, 1, 0.38)
                    font.family: root.fontFamily
                    font.pixelSize: 13 * root.ui
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: passwordInput.forceActiveFocus()
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * root.ui
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.passwordVisible ? "◉" : "○"
                    color: root.dimColor
                    font.family: root.fontFamily
                    font.pixelSize: 14 * root.ui
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8 * root.ui
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.passwordVisible = !root.passwordVisible
                    }
                }
            }

            // submit
            Rectangle {
                width: parent.width
                height: 40 * root.ui
                radius: 11 * root.ui
                color: enterMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.09)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.28)
                opacity: root.status === "validating" || root.status === "starting" ? 0.55 : 1

                Text {
                    anchors.centerIn: parent
                    text: root.status === "validating" ? "VALIDANDO…"
                        : root.status === "starting" ? "INICIANDO…"
                        : "ENTRAR"
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 11 * root.ui
                    font.bold: true
                    font.letterSpacing: 1.8 * root.ui
                }
                MouseArea {
                    id: enterMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: root.status !== "validating" && root.status !== "starting"
                    onClicked: root.submit()
                }
            }

            // fingerprint hint
            Text {
                width: parent.width
                text: root.status === "info" ? "Coloca el dedo en el lector o escribe la contraseña"
                    : "Huella dactilar o contraseña"
                color: Qt.rgba(1, 1, 1, 0.42)
                font.family: root.fontFamily
                font.pixelSize: 10 * root.ui
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }
    }

    // ---- footer -------------------------------------------------------------
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 34 * root.ui
        spacing: 14 * root.ui

        Text {
            text: "Hyprland"
            color: root.dimColor
            font.family: root.fontFamily
            font.pixelSize: 11 * root.ui
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: "·"
            color: Qt.rgba(1, 1, 1, 0.25)
            font.family: root.fontFamily
            font.pixelSize: 11 * root.ui
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: "Login clásico"
            color: Qt.rgba(1, 1, 1, 0.55)
            font.family: root.fontFamily
            font.pixelSize: 11 * root.ui
            anchors.verticalCenter: parent.verticalCenter
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6 * root.ui
                enabled: root.status !== "starting"
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.classicLogin()
            }
        }
    }

    Component.onCompleted: passwordInput.forceActiveFocus()
}
