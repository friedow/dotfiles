import QtQuick
import Quickshell

// Renders the README's screenshot of $SCREENSHOT_STATE ("password", "touch" or "failed") in $SCREENSHOT_THEME ("light"
// or "dark") to $SCREENSHOT_OUT. The package polkit-agent-screenshots runs it, see default.nix.
ShellRoot {
    id: screenshot

    readonly property string state: Quickshell.env("SCREENSHOT_STATE")
    readonly property bool dark: Quickshell.env("SCREENSHOT_THEME") === "dark"

    FloatingWindow {
        implicitWidth: prompt.implicitWidth
        implicitHeight: prompt.implicitHeight

        AuthPrompt {
            id: prompt

            anchors.fill: parent
            animated: false
            palette.window: screenshot.dark ? "#1e1e2e" : "#ffffff"
            palette.windowText: screenshot.dark ? "#cdd6f4" : "#565976"
            palette.base: screenshot.dark ? "#181825" : "#f6f7f9"
            palette.text: screenshot.dark ? "#cdd6f4" : "#565976"
            palette.button: screenshot.dark ? "#313244" : "#dcdee5"
            palette.buttonText: screenshot.dark ? "#cdd6f4" : "#565976"
            palette.highlight: screenshot.dark ? "#89b4fa" : "#1e66f5"
            palette.highlightedText: screenshot.dark ? "#1e1e2e" : "#ffffff"
            palette.placeholderText: screenshot.dark ? "#6c7086" : "#babec9"
            requester: ({
                    name: "kitty",
                    icon: `file://${Quickshell.env("REQUESTER_ICON")}`,
                    launch: {
                        command: ["nixos-rebuild", "switch"],
                        user: "root"
                    }
                })

            flow: MockFlow {
                isResponseRequired: screenshot.state !== "touch"
                failed: screenshot.state === "failed"
                supplementaryMessage: screenshot.state === "touch" ? prompt.touchCue : ""
            }
        }
    }

    // gives the window time to get the focus and the icon time to load
    Timer {
        interval: 3000
        running: true
        onTriggered: prompt.grabToImage(result => {
            result.saveToFile(Quickshell.env("SCREENSHOT_OUT"));
            Qt.quit();
        })
    }
}
