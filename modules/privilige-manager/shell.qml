//@ pragma AppId polkit-agent

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit

// Colors, font and the pam_u2f touch prompt are substituted from stylix by ./default.nix.
ShellRoot {
    component Label: Text {
        Layout.fillWidth: true
        color: "@base05@"
        font.family: "@fontFamily@"
        font.pointSize: @fontSize@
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
        color: primary ? "@base0D@" : "@base02@"
        opacity: enabled ? 1 : 0.5

        Label {
            id: label

            anchors.fill: parent
            color: button.primary ? "@base00@" : "@base05@"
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

        strokeColor: "@base0A@"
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
        implicitWidth: 56
        implicitHeight: 128

        // USB-C plug
        Rectangle {
            id: plug
            anchors.horizontalCenter: parent.horizontalCenter
            width: 23
            height: 30
            radius: 1
            color: "@base03@"
        }

        // Connector
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: plug.bottom
            width: 25
            height: 15
            radius: 1
            color: "@base05@"
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 102
            radius: 5
            color: "@base05@"

            // fingerprint sensor ring
            Rectangle {
                id: sensor

                anchors.centerIn: parent
                width: 40
                height: 40
                radius: 20
                color: "transparent"
                border.width: 3
                border.color: "@base03@"
            }

            // fingerprint, pulsing like the LED of a key waiting for touch
            Shape {
                anchors.centerIn: sensor
                width: 28
                height: 28
                preferredRendererType: Shape.CurveRenderer

                FingerprintRidge {
                    ridgeRadius: 4
                    arcStart: 150
                    arcSweep: 240
                }

                FingerprintRidge {
                    ridgeRadius: 8
                    arcStart: 125
                    arcSweep: 290
                }

                FingerprintRidge {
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
                color: "@base01@"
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
            border.color: "@base05@"
        }

        // shaft
        Rectangle {
            x: 22
            y: 50
            width: 12
            height: 78
            radius: 2
            color: "@base05@"
        }

        // bit
        Repeater {
            model: [16, 10]

            Rectangle {
                required property int modelData
                required property int index

                x: 32
                y: 96 + index * 16
                width: modelData
                height: 10
                radius: 2
                color: "@base05@"
            }
        }
    }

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
            // pam_u2f announced itself and blocks until the key is touched
            readonly property bool awaitingTouch: flow !== null && !flow.isResponseRequired && !submitting && !flow.supplementaryIsError && flow.supplementaryMessage === "@touchPrompt@"
            // pam_unix asked for a password or is verifying it
            readonly property bool awaitingPassword: (flow?.isResponseRequired ?? false) || submitting
            // command lines of the process that requested the action (for pkexec the process that ran it, e.g. the shell)
            // and of the process that asked polkit about it (pkexec itself)
            readonly property var subjectArgv: parseCmdline(subjectCmdline.text())
            readonly property var callerArgv: parseCmdline(callerCmdline.text())
            readonly property string description: describe(subjectArgv, callerArgv)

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

            function cmdlinePath(detail) {
                const pid = flow?.details[detail];
                return pid ? `/proc/${pid}/cmdline` : "";
            }

            // arguments in /proc/<pid>/cmdline are terminated by NUL
            function parseCmdline(cmdline) {
                return cmdline === "" ? [] : cmdline.replace(/\0$/, "").split("\0");
            }

            // login shells prefix argv[0] with a dash
            function programName(argv) {
                return (argv[0] ?? "").split("/").pop().replace(/^-/, "");
            }

            function escapeHtml(text) {
                return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            }

            function describe(subject, caller) {
                const message = escapeHtml(flow?.message ?? "");
                const requester = programName(subject);
                if (requester === "")
                    return message;

                if (programName(caller) === "pkexec") {
                    // skip pkexec's own options, see pkexec(1)
                    let user = "root";
                    let i = 1;
                    for (; i < caller.length; i++) {
                        if (caller[i] === "--user" || caller[i] === "-u")
                            user = caller[++i] ?? user;
                        else if (caller[i] !== "--disable-internal-agent" && caller[i] !== "--keep-cwd")
                            break;
                    }
                    if (i < caller.length) {
                        const command = caller.slice(i).map(arg => /\s/.test(arg) ? `'${arg}'` : arg).join(" ");
                        return `<b>${escapeHtml(requester)}</b> wants to run <b>${escapeHtml(command)}</b> as ${user === "root" ? "the super user" : escapeHtml(user)}.`;
                    }
                }

                return `${message} Requested by <b>${escapeHtml(requester)}</b>.`;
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
            }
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

            FileView {
                id: subjectCmdline

                path: window.cmdlinePath("polkit.subject-pid")
                blockLoading: true
                printErrors: false
            }

            FileView {
                id: callerCmdline

                path: window.cmdlinePath("polkit.caller-pid")
                blockLoading: true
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
                    color: "@base01@"
                    opacity: @opacity@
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
                    }

                    Label {
                        text: "Authentication required"
                        font.pointSize: 20
                        font.bold: true
                    }

                    Label {
                        textFormat: Text.StyledText
                        text: window.description
                    }

                    // a space keeps the line's height before pam reports which factor it waits for
                    Label {
                        text: window.awaitingTouch ? "@touchPrompt@" : window.awaitingPassword ? "Type your password to allow this." : " "
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: window.awaitingPassword
                        implicitHeight: 40
                        radius: 5
                        color: "@base00@"
                        border.width: 1
                        border.color: password.activeFocus ? "@base0D@" : "@base03@"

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
                            color: "@base05@"
                            selectionColor: "@base0D@"
                            selectedTextColor: "@base00@"
                            font.family: "@fontFamily@"
                            font.pointSize: @fontSize@
                            onAccepted: window.submit()

                            Label {
                                anchors.fill: parent
                                visible: password.text === ""
                                text: (window.flow?.inputPrompt ?? "").replace(/:\s*$/, "")
                                opacity: 0.5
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
                        color: "@base08@"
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
