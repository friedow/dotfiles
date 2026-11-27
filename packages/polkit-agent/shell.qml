//@ pragma AppId polkit-agent
// Colors come from the Qt palette. Styles such as Kvantum, which qt6ct applies, only set it for a QApplication.
//@ pragma UseQApplication

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Widgets

ShellRoot {
    component Label: Text {
        Layout.fillWidth: true
        color: palette.windowText
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
    }

    component ActionButton: Rectangle {
        id: button

        property alias text: label.text
        property bool primary: false

        signal clicked

        Layout.fillWidth: true
        implicitHeight: 40
        radius: 5
        color: primary ? palette.highlight : palette.button
        opacity: enabled ? 1 : 0.5

        Label {
            id: label

            anchors.fill: parent
            color: button.primary ? palette.highlightedText : palette.buttonText
            font.bold: true
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    component FingerprintRidge: ShapePath {
        id: ridge

        property real ridgeRadius
        property real arcStart
        property real arcSweep

        strokeWidth: 2.5
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap

        PathAngleArc {
            centerX: 14
            centerY: 14
            radiusX: ridge.ridgeRadius
            radiusY: ridge.ridgeRadius
            startAngle: ridge.arcStart
            sweepAngle: ridge.arcSweep
        }
    }

    // YubiKey Bio: USB-C plug, fingerprint sensor in the center
    component YubiKey: Item {
        // light parts: plug and sensor ring
        readonly property color muted: Qt.tint(palette.window, Qt.alpha(palette.windowText, 0.3))

        implicitWidth: 56
        implicitHeight: 128

        // USB-C plug
        Rectangle {
            id: plug
            anchors.horizontalCenter: parent.horizontalCenter
            width: 23
            height: 30
            radius: 1
            color: muted
        }

        // Connector
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: plug.bottom
            width: 25
            height: 15
            radius: 1
            color: palette.windowText
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 102
            radius: 5
            color: palette.windowText

            // fingerprint sensor ring
            Rectangle {
                id: sensor

                anchors.centerIn: parent
                width: 40
                height: 40
                radius: 20
                color: "transparent"
                border.width: 3
                border.color: muted
            }

            // fingerprint, pulsing like the LED of a key waiting for touch
            Shape {
                anchors.centerIn: sensor
                width: 28
                height: 28
                preferredRendererType: Shape.CurveRenderer

                FingerprintRidge {
                    strokeColor: palette.highlight
                    ridgeRadius: 4
                    arcStart: 150
                    arcSweep: 240
                }

                FingerprintRidge {
                    strokeColor: palette.highlight
                    ridgeRadius: 8
                    arcStart: 125
                    arcSweep: 290
                }

                FingerprintRidge {
                    strokeColor: palette.highlight
                    ridgeRadius: 12
                    arcStart: 140
                    arcSweep: 260
                }

                SequentialAnimation on opacity {
                    loops: Animation.Infinite

                    NumberAnimation {
                        to: 0.3
                        duration: 1500
                        easing.type: Easing.InOutSine
                    }

                    NumberAnimation {
                        to: 1
                        duration: 1500
                        easing.type: Easing.InOutSine
                    }
                }
            }

            // key ring hole
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                width: 12
                height: 12
                radius: 6
                color: palette.window
            }
        }
    }

    component Key: Item {
        implicitWidth: 56
        implicitHeight: 128

        // bow
        Rectangle {
            width: 56
            height: 56
            radius: 28
            color: "transparent"
            border.width: 12
            border.color: palette.windowText
        }

        // shaft
        Rectangle {
            x: 22
            y: 50
            width: 12
            height: 78
            radius: 2
            color: palette.windowText
        }

        // bit
        Repeater {
            model: [16, 10]

            Rectangle {
                required property int modelData
                required property int index

                // on the left, the requesting program's icon covers the bottom right
                x: 24 - modelData
                y: 96 + index * 16
                width: modelData
                height: 10
                radius: 2
                color: palette.windowText
            }
        }
    }

    // desktop entries load asynchronously, so start before the first request looks them up
    Component.onCompleted: DesktopEntries.applications

    PolkitAgent {
        id: agent

        // Authenticate as the current user when the action admits several identities.
        onAuthenticationRequestStarted: {
            const user = Quickshell.env("USER");
            for (let i = 0; i < flow.identities.length; i++) {
                const identity = flow.identities[i];
                if (!identity.isGroup && identity.string === user) {
                    flow.selectedIdentity = identity;
                    return;
                }
            }
        }
    }

    LazyLoader {
        active: agent.isActive

        FloatingWindow {
            id: window

            readonly property var flow: agent.flow
            // pam_unix is verifying a submitted password
            property bool submitting: false
            // pam_u2f announced itself with its default cue (enabled with its `cue` option) and blocks until the key is
            // touched; see DEFAULT_CUE in pam_u2f's util.h
            readonly property bool awaitingTouch: flow !== null && !flow.isResponseRequired && !submitting && !flow.supplementaryIsError && flow.supplementaryMessage === "Please touch the FIDO authenticator."
            // pam_unix asked for a password or is verifying it
            readonly property bool awaitingPassword: (flow?.isResponseRequired ?? false) || submitting
            // name and icon of the process that requested the action (for pkexec the process that ran it, e.g. the shell)
            property string requesterName: ""
            property string requesterIcon: ""
            property string description: ""

            function submit() {
                if (!flow?.isResponseRequired)
                    return;
                submitting = true;
                flow.submit(password.text);
                password.text = "";
            }

            function cancel() {
                flow?.cancelAuthenticationRequest();
            }

            function readProc(pid, file) {
                proc.path = `/proc/${pid}/${file}`;
                return proc.text();
            }

            // arguments in /proc/<pid>/cmdline are terminated by NUL
            function commandLine(pid) {
                const cmdline = readProc(pid, "cmdline");
                return cmdline === "" ? [] : cmdline.replace(/\0$/, "").split("\0");
            }

            // the command name in parentheses may contain spaces, the parent pid is the second field after it
            function parentPid(pid) {
                const stat = readProc(pid, "stat");
                return stat === "" ? "" : stat.slice(stat.lastIndexOf(")") + 2).split(" ")[1];
            }

            // login shells prefix argv[0] with a dash
            function programName(argv) {
                return (argv[0] ?? "").split("/").pop().replace(/^-/, "");
            }

            function desktopEntry(argv) {
                const name = programName(argv);
                return name === "" ? null : DesktopEntries.heuristicLookup(name);
            }

            // icon of the process or of its closest ancestor that has one, e.g. the terminal a shell runs in
            function findIcon(pid) {
                for (let depth = 0; pid && pid !== "0" && pid !== "1" && depth < 8; depth++) {
                    const icon = desktopEntry(commandLine(pid))?.icon ?? "";
                    const source = icon.startsWith("/") ? `file://${icon}` : icon === "" ? "" : Quickshell.iconPath(icon, true);
                    if (source !== "")
                        return source;
                    pid = parentPid(pid);
                }
                return "";
            }

            function escapeHtml(text) {
                return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            }

            // describes the command a launcher like pkexec or sudo runs, after skipping the launcher's own options;
            // empty if it runs no command, e.g. sudo -v
            function describeCommand(argv, optionsWithValue) {
                let user = "root";
                let i = 1;
                for (; i < argv.length; i++) {
                    const arg = argv[i];
                    if (arg === "--") {
                        i++;
                        break;
                    }
                    // sudo also takes environment assignments among its options, e.g. kitty's shell integration runs
                    // `sudo TERMINFO=… …`; pkexec fails to find such a program before it asks polkit
                    if (!arg.startsWith("-") && !arg.startsWith("/") && !arg.startsWith("=") && arg.includes("="))
                        continue;
                    if (!arg.startsWith("-") || arg === "-")
                        break;

                    let option = arg;
                    let value;
                    if (arg.startsWith("--")) {
                        const separator = arg.indexOf("=");
                        if (separator !== -1) {
                            option = arg.slice(0, separator);
                            value = arg.slice(separator + 1);
                        } else if (optionsWithValue.includes(arg)) {
                            value = argv[++i];
                        }
                    } else {
                        // short options may be combined, e.g. -Eu root or -uroot
                        for (let j = 1; j < arg.length; j++) {
                            option = `-${arg[j]}`;
                            if (optionsWithValue.includes(option)) {
                                value = j + 1 < arg.length ? arg.slice(j + 1) : argv[++i];
                                break;
                            }
                        }
                    }
                    if ((option === "-u" || option === "--user") && value)
                        user = value;
                }
                if (i >= argv.length)
                    return "";

                const command = argv.slice(i).map(arg => /\s/.test(arg) ? `'${arg}'` : arg).join(" ");
                return `Wants to run <b>${escapeHtml(command)}</b> as ${user === "root" ? "the super user" : escapeHtml(user)}.`;
            }

            function resolveRequester() {
                const subjectPid = flow?.details["polkit.subject-pid"] ?? "";
                const callerPid = flow?.details["polkit.caller-pid"] ?? "";
                const subject = subjectPid === "" ? [] : commandLine(subjectPid);
                const caller = callerPid === "" ? [] : commandLine(callerPid);

                let requesterPid = subjectPid;
                let command = "";
                if (programName(caller) === "pkexec") {
                    // pkexec makes the process that ran it the subject; see pkexec(1) for its options
                    command = describeCommand(caller, ["--user", "-u"]);
                } else if (programName(subject) === "sudo") {
                    // sudo asks polkit through pam_exec with itself as the subject, see modules/privilige-manager.nix;
                    // see sudo(8) for the options that take a value
                    requesterPid = parentPid(subjectPid);
                    command = describeCommand(subject, ["-a", "-C", "-c", "-D", "-g", "-h", "-p", "-R", "-r", "-T", "-t", "-U", "-u", "--auth-type", "--chdir", "--chroot", "--close-from", "--command-timeout", "--group", "--host", "--login-class", "--other-user", "--prompt", "--role", "--type", "--user"]);
                }
                const requester = requesterPid === "" ? [] : commandLine(requesterPid);

                requesterName = desktopEntry(requester)?.name || programName(requester);
                requesterIcon = requesterPid === "" ? "" : findIcon(requesterPid);
                description = command || escapeHtml(flow?.message ?? "");
            }

            title: "Authenticate"
            // equal minimum and maximum size make niri open the window floating; the height follows the content
            implicitWidth: 350
            implicitHeight: content.implicitHeight + 2 * content.anchors.margins
            minimumSize: Qt.size(implicitWidth, implicitHeight)
            maximumSize: Qt.size(implicitWidth, implicitHeight)
            color: "transparent"

            onFlowChanged: {
                submitting = false;
                password.text = "";
                resolveRequester();
            }
            Component.onCompleted: resolveRequester()
            onClosed: cancel()

            Connections {
                function onIsResponseRequiredChanged() {
                    if (!window.flow.isResponseRequired)
                        return;
                    window.submitting = false;
                    Qt.callLater(() => password.forceActiveFocus());
                }

                function onAuthenticationFailed() {
                    window.submitting = false;
                }

                target: window.flow
            }

            // reads /proc synchronously for resolveRequester()
            FileView {
                id: proc

                blockAllReads: true
                printErrors: false
            }

            Item {
                anchors.fill: parent

                Shortcut {
                    sequence: "Escape"
                    onActivated: window.cancel()
                }

                Rectangle {
                    anchors.fill: parent
                    color: palette.window
                }

                ColumnLayout {
                    id: content

                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 24
                    spacing: 16

                    // reserves its space in every state so the window keeps its height
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 56
                        implicitHeight: 128

                        YubiKey {
                            visible: window.awaitingTouch
                        }

                        Key {
                            visible: window.awaitingPassword
                        }

                        // icon of the requesting program
                        Rectangle {
                            anchors.right: parent.right
                            anchors.rightMargin: -20
                            anchors.bottom: parent.bottom
                            visible: window.requesterIcon !== "" && (window.awaitingTouch || window.awaitingPassword)
                            width: 40
                            height: 40
                            radius: 10
                            color: palette.window

                            IconImage {
                                anchors.centerIn: parent
                                implicitSize: 32
                                source: window.requesterIcon
                            }
                        }
                    }

                    Label {
                        text: window.requesterName || "Authentication required"
                        font.pointSize: 20
                        font.bold: true
                    }

                    Label {
                        textFormat: Text.StyledText
                        text: window.description
                    }

                    // a space keeps the line's height before pam reports which factor it waits for
                    Label {
                        text: window.awaitingTouch ? "Touch your YubiKey to allow this." : window.awaitingPassword ? "Type your password to allow this." : " "
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: window.awaitingPassword
                        implicitHeight: 40
                        radius: 5
                        color: palette.base
                        border.width: 1
                        border.color: password.activeFocus ? palette.highlight : Qt.tint(palette.base, Qt.alpha(palette.text, 0.3))

                        TextInput {
                            id: password

                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            focus: true
                            enabled: window.flow?.isResponseRequired ?? false
                            echoMode: window.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                            color: palette.text
                            selectionColor: palette.highlight
                            selectedTextColor: palette.highlightedText
                            onAccepted: window.submit()

                            Label {
                                anchors.fill: parent
                                visible: password.text === ""
                                text: (window.flow?.inputPrompt ?? "").replace(/:\s*$/, "")
                                color: palette.placeholderText
                                horizontalAlignment: Text.AlignLeft
                                verticalAlignment: Text.AlignVCenter
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Label {
                        visible: text !== ""
                        text: window.flow?.supplementaryIsError ? window.flow.supplementaryMessage : window.flow?.failed ? "Authentication failed" : ""
                        // QPalette has no role for errors
                        color: "#c01c28"
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        ActionButton {
                            text: "Cancel"
                            onClicked: window.cancel()
                        }

                        ActionButton {
                            visible: !window.awaitingTouch
                            enabled: window.flow?.isResponseRequired ?? false
                            primary: true
                            text: "Authenticate"
                            onClicked: window.submit()
                        }
                    }
                }
            }
        }
    }
}
