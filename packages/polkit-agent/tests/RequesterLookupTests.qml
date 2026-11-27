import QtQuick
import Quickshell

// Looks up processes that the check polkit-agent-tests starts, see default.nix: a terminal with a desktop entry runs a
// shell, which runs a fake sudo and a fake pkexec. Their ids are in the environment.
Scope {
    function run(t) {
        const pid = name => Quickshell.env(`${name}_PID`);
        const lookup = details => requesterLookup.lookup({
                details
            });
        const terminalIcon = `file://${Quickshell.env("TERMINAL_ICON")}`;
        const nobody = {
            name: "",
            icon: "",
            launch: null
        };

        // the fake sudo's command name contains parentheses, which /proc/<pid>/stat puts the command name in
        t.test("sudo: the requester is the program that ran sudo, with the icon of its terminal", () => {
            t.compare(lookup({
                "polkit.subject-pid": pid("SUDO")
            }), {
                name: "bash",
                icon: terminalIcon,
                launch: {
                    command: ["nixos-rebuild", "switch"],
                    user: "bob"
                }
            });
        });

        t.test("pkexec: the requester is the program that ran pkexec", () => {
            t.compare(lookup({
                "polkit.subject-pid": pid("SHELL"),
                "polkit.caller-pid": pid("PKEXEC")
            }), {
                name: "bash",
                icon: terminalIcon,
                launch: {
                    command: ["ls", "-l"],
                    user: "alice"
                }
            });
        });

        t.test("other requests run no command", () => {
            t.compare(lookup({
                "polkit.subject-pid": pid("SHELL"),
                "polkit.caller-pid": pid("TERMINAL")
            }), {
                name: "bash",
                icon: terminalIcon,
                launch: null
            });
        });

        t.test("a program with a desktop entry shows the entry's name", () => {
            t.compare(lookup({
                "polkit.subject-pid": pid("TERMINAL")
            }), {
                name: "Fake Terminal",
                icon: terminalIcon,
                launch: null
            });
        });

        t.test("a process that is gone has no requester", () => {
            t.compare(lookup({
                "polkit.subject-pid": pid("GONE")
            }), nobody);
        });

        // an empty pid must not read /proc/cmdline, the kernel's command line
        t.test("a request without pids has no requester", () => {
            t.compare(lookup({}), nobody);
            t.compare(requesterLookup.lookup(null), nobody);
        });
    }

    RequesterLookup {
        id: requesterLookup
    }
}
