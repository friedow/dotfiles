import QtQuick
import QtQuick.Layouts

Rectangle {
    id: button

    property alias text: label.text
    property bool primary: false

    signal clicked

    Layout.fillWidth: true
    implicitHeight: 40
    radius: 5
    color: primary ? palette.highlight : palette.button
    opacity: enabled ? 1 : 0.5

    Text {
        id: label

        anchors.fill: parent
        color: button.primary ? palette.highlightedText : palette.buttonText
        font.bold: true
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
