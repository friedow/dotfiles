import QtQuick
import QtQuick.Layouts

// a centered paragraph of the dialog
Text {
    Layout.fillWidth: true
    color: palette.windowText
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
}
