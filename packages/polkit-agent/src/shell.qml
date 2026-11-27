//@ pragma AppId polkit-agent
// Colors come from the Qt palette. Styles such as Kvantum, which qt6ct applies, only set it for a QApplication.
//@ pragma UseQApplication

import QtQuick
import Quickshell
import Quickshell.Services.Polkit

ShellRoot {
    // desktop entries load asynchronously, so start before the first request looks them up
    Component.onCompleted: DesktopEntries.applications

    PolkitAgent {
        id: agent

        // Authenticate as the current user when the action admits several identities.
        onAuthenticationRequestStarted: {
            const user = Quickshell.env("USER");
            const isUser = identity => !identity.isGroup && identity.string === user;
            const identity = Array.from(flow.identities).find(isUser);
            if (identity)
                flow.selectedIdentity = identity;
        }
    }

    LazyLoader {
        active: agent.isActive

        AuthDialog {
            flow: agent.flow
        }
    }
}
