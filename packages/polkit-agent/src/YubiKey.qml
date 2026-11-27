import QtQuick

// YubiKey Bio: USB-C plug on top, fingerprint sensor in the center
Item {
    id: yubiKey

    // color of the light parts: plug and sensor ring
    readonly property color muted: Qt.tint(palette.window, Qt.alpha(palette.windowText, 0.3))
    // the fingerprint pulses; when it doesn't, it is fully visible
    property bool pulsing: true

    implicitWidth: 56
    implicitHeight: 128

    // USB-C plug
    Rectangle {
        id: plug

        anchors.horizontalCenter: parent.horizontalCenter
        width: 23
        height: 30
        radius: 1
        color: yubiKey.muted
    }

    // collar around the base of the plug
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: plug.bottom
        width: 25
        height: 15
        radius: 1
        color: palette.windowText
    }

    // body
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 102
        radius: 5
        color: palette.windowText

        // sensor ring
        Rectangle {
            id: sensor

            anchors.centerIn: parent
            width: 40
            height: 40
            radius: 20
            color: "transparent"
            border.width: 3
            border.color: yubiKey.muted
        }

        // fingerprint, pulsing like the LED of a key waiting for touch
        Item {
            anchors.centerIn: sensor
            width: 28
            height: 28

            FingerprintRidge {
                radius: 4
                startAngle: 150
                sweepAngle: 240
            }

            FingerprintRidge {
                radius: 8
                startAngle: 125
                sweepAngle: 290
            }

            FingerprintRidge {
                radius: 12
                startAngle: 140
                sweepAngle: 260
            }

            SequentialAnimation on opacity {
                running: yubiKey.pulsing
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
