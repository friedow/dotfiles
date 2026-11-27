import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Polkit
import Quickshell.Widgets
import "commandline.js" as CommandLine

FloatingWindow {
    id: dialog

    // A queued request replaces the flow while the dialog is open. When the last request ends, the flow becomes null
    // before the dialog unloads, so every access checks for null.
    required property AuthFlow flow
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
    // the program that requested the action, see RequesterLookup.lookup(); null until the dialog completes
    property var requester: null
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

    title: "Authenticate"
    // equal minimum and maximum size make niri open the window floating; the height follows the content
    implicitWidth: 350
    implicitHeight: content.implicitHeight + 2 * content.anchors.margins
    minimumSize: Qt.size(implicitWidth, implicitHeight)
    maximumSize: Qt.size(implicitWidth, implicitHeight)
    color: contentItem.palette.window

    onFlowChanged: {
        submitting = false;
        passwordField.text = "";
        requester = requesterLookup.lookup(flow);
    }
    // onFlowChanged only reports later flows
    Component.onCompleted: requester = requesterLookup.lookup(flow)
    onClosed: cancel()

    Connections {
        function onIsResponseRequiredChanged() {
            if (!dialog.flow?.isResponseRequired)
                return;
            dialog.submitting = false;
            Qt.callLater(() => passwordField.forceActiveFocus());
        }

        function onAuthenticationFailed() {
            dialog.submitting = false;
        }

        target: dialog.flow
    }

    RequesterLookup {
        id: requesterLookup
    }

    Shortcut {
        sequence: "Escape"
        onActivated: dialog.cancel()
    }

    ColumnLayout {
        id: content

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 24
        spacing: 16

        // keeps its size while it shows nothing, so the dialog keeps its height
        Item {
            Layout.alignment: Qt.AlignHCenter
            // both drawings have the same size
            implicitWidth: key.implicitWidth
            implicitHeight: key.implicitHeight

            Key {
                id: key

                visible: dialog.awaiting === "password"
            }

            YubiKey {
                visible: dialog.awaiting === "touch"
            }

            // icon of the requesting program
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: -20
                anchors.bottom: parent.bottom
                visible: !!dialog.requester?.icon && dialog.awaiting !== ""
                width: 40
                height: 40
                radius: 10
                color: palette.window

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 32
                    source: dialog.requester?.icon ?? ""
                }
            }
        }

        Label {
            text: dialog.requester?.name || "Authentication required"
            font.pointSize: 20
            font.bold: true
        }

        Label {
            textFormat: Text.StyledText
            text: dialog.description
        }

        Label {
            text: dialog.hint
        }

        Rectangle {
            id: passwordBox

            readonly property color unfocusedBorder: Qt.tint(palette.base, Qt.alpha(palette.text, 0.3))

            Layout.fillWidth: true
            visible: dialog.awaiting === "password"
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
                enabled: dialog.flow?.isResponseRequired ?? false
                echoMode: dialog.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                color: palette.text
                selectionColor: palette.highlight
                selectedTextColor: palette.highlightedText
                onAccepted: dialog.submit()

                // placeholder
                Text {
                    anchors.fill: parent
                    visible: passwordField.text === ""
                    // PAM prompts end with a colon, e.g. "Password: "
                    text: (dialog.flow?.inputPrompt ?? "").replace(/:\s*$/, "")
                    color: palette.placeholderText
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }
        }

        Label {
            visible: text !== ""
            text: dialog.errorMessage
            // QPalette has no role for errors
            color: "#c01c28"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            ActionButton {
                text: "Cancel"
                onClicked: dialog.cancel()
            }

            ActionButton {
                visible: dialog.awaiting !== "touch"
                enabled: dialog.flow?.isResponseRequired ?? false
                primary: true
                text: "Authenticate"
                onClicked: dialog.submit()
            }
        }
    }
}
