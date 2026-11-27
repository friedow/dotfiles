import QtQuick

// The bit points left, since the requesting program's icon covers the bottom right.
Item {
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

    // bit, its teeth end at the shaft
    Rectangle {
        x: 8
        y: 96
        width: 16
        height: 10
        radius: 2
        color: palette.windowText
    }

    Rectangle {
        x: 14
        y: 112
        width: 10
        height: 10
        radius: 2
        color: palette.windowText
    }
}
