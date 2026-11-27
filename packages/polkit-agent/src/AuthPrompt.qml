import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "commandline.js" as CommandLine

// The content of the dialog: who asks for what, and the password field or the security key to answer.
Rectangle {
    id: prompt

    // The AuthFlow of the request, typed QtObject so that tests can pass a mock. A queued request replaces it while the
    // prompt is shown. When the last request ends, it becomes null before the dialog unloads, so every access checks
    // for null.
    required property QtObject flow
    // the program that requested the action, see RequesterLookup.lookup()
    property var requester: null
    // false stops the fingerprint's pulse and the cursor's blinking, so that screenshots are reproducible
    property bool animated: true
    // pam_unix is verifying a submitted password
    property bool submitting: false
    // pam_u2f's DEFAULT_CUE (see its util.h), sent with its `cue` option when it blocks until the key is touched
    readonly property string touchCue: "Please touch the FIDO authenticator."
    // what PAM waits for: "password", "touch", or "" until it reports it
    readonly property string awaiting: {
        if (flow?.isResponseRequired || submitting)
            return "password";
        if (!flow?.supplementaryIsError && flow?.supplementaryMessage === touchCue)
            return "touch";
        return "";
    }
    // StyledText
    readonly property string description: {
        if (requester?.launch)
            return CommandLine.describeLaunch(requester.launch);
        return CommandLine.escapeHtml(flow?.message ?? "");
    }
    // a space keeps the line's height until PAM reports what it waits for
    readonly property string hint: {
        switch (awaiting) {
        case "password":
            return "Type your password to allow this.";
        case "touch":
            return "Touch your YubiKey to allow this.";
        default:
            return " ";
        }
    }
    readonly property string errorMessage: {
        if (flow?.supplementaryIsError)
            return flow.supplementaryMessage;
        if (flow?.failed)
            return "Authentication failed";
        return "";
    }

    function submit() {
        if (!flow?.isResponseRequired)
            return;
        submitting = true;
        flow.submit(passwordField.text);
        passwordField.text = "";
    }

    function cancel() {
        flow?.cancelAuthenticationRequest();
    }

    implicitWidth: 350
    implicitHeight: content.implicitHeight + 2 * content.anchors.margins
    color: palette.window

    onFlowChanged: {
        submitting = false;
        passwordField.text = "";
    }

    Connections {
        function onIsResponseRequiredChanged() {
            if (!prompt.flow?.isResponseRequired)
                return;
            prompt.submitting = false;
            Qt.callLater(() => passwordField.forceActiveFocus());
        }

        function onAuthenticationFailed() {
            prompt.submitting = false;
        }

        target: prompt.flow
    }

    Shortcut {
        sequence: "Escape"
        onActivated: prompt.cancel()
    }

    ColumnLayout {
        id: content

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 24
        spacing: 16

        // keeps its size while it shows nothing, so the prompt keeps its height
        Item {
            Layout.alignment: Qt.AlignHCenter
            // both drawings have the same size
            implicitWidth: key.implicitWidth
            implicitHeight: key.implicitHeight

            Key {
                id: key

                visible: prompt.awaiting === "password"
            }

            YubiKey {
                visible: prompt.awaiting === "touch"
                pulsing: prompt.animated
            }

            // icon of the requesting program
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: -20
                anchors.bottom: parent.bottom
                visible: !!prompt.requester?.icon && prompt.awaiting !== ""
                width: 40
                height: 40
                radius: 10
                color: palette.window

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 32
                    source: prompt.requester?.icon ?? ""
                }
            }
        }

        Label {
            text: prompt.requester?.name || "Authentication required"
            font.pointSize: 20
            font.bold: true
        }

        Label {
            textFormat: Text.StyledText
            text: prompt.description
        }

        Label {
            text: prompt.hint
        }

        Rectangle {
            id: passwordBox

            readonly property color unfocusedBorder: Qt.tint(palette.base, Qt.alpha(palette.text, 0.3))

            Layout.fillWidth: true
            visible: prompt.awaiting === "password"
            implicitHeight: 40
            radius: 5
            color: palette.base
            border.width: 1
            border.color: passwordField.activeFocus ? palette.highlight : passwordBox.unfocusedBorder

            TextInput {
                id: passwordField

                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                focus: true
                enabled: prompt.flow?.isResponseRequired ?? false
                echoMode: prompt.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                color: palette.text
                selectionColor: palette.highlight
                selectedTextColor: palette.highlightedText
                // the default cursor blinks
                cursorDelegate: prompt.animated ? null : steadyCursor
                onAccepted: prompt.submit()

                Component {
                    id: steadyCursor

                    // like the default cursor
                    Rectangle {
                        width: 1
                        color: passwordField.color
                    }
                }

                // placeholder
                Text {
                    anchors.fill: parent
                    visible: passwordField.text === ""
                    // PAM prompts end with a colon, e.g. "Password: "
                    text: (prompt.flow?.inputPrompt ?? "").replace(/:\s*$/, "")
                    color: palette.placeholderText
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }
        }

        Label {
            visible: text !== ""
            text: prompt.errorMessage
            // QPalette has no role for errors
            color: "#c01c28"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            ActionButton {
                text: "Cancel"
                onClicked: prompt.cancel()
            }

            ActionButton {
                visible: prompt.awaiting !== "touch"
                enabled: prompt.flow?.isResponseRequired ?? false
                primary: true
                text: "Authenticate"
                onClicked: prompt.submit()
            }
        }
    }
}
