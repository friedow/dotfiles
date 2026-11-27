import QtQuick
import Quickshell
import Quickshell.Services.Polkit

FloatingWindow {
    id: dialog

    required property AuthFlow flow

    title: "Authenticate"
    // equal minimum and maximum size make niri open the window floating; the height follows the content
    implicitWidth: prompt.implicitWidth
    implicitHeight: prompt.implicitHeight
    minimumSize: Qt.size(implicitWidth, implicitHeight)
    maximumSize: Qt.size(implicitWidth, implicitHeight)

    onFlowChanged: prompt.requester = requesterLookup.lookup(flow)
    // onFlowChanged only reports later flows
    Component.onCompleted: prompt.requester = requesterLookup.lookup(flow)
    onClosed: prompt.cancel()

    RequesterLookup {
        id: requesterLookup
    }

    AuthPrompt {
        id: prompt

        anchors.fill: parent
        flow: dialog.flow
    }
}
