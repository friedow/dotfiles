import QtQuick
import "commandline.js" as CommandLine

QtObject {
    function run(t) {
        const sudo = argv => CommandLine.parseLaunch(argv, CommandLine.sudo);
        const pkexec = argv => CommandLine.parseLaunch(argv, CommandLine.pkexec);

        t.test("sudo runs the command as root by default", () => {
            t.compare(sudo(["sudo", "nixos-rebuild", "switch"]), {
                command: ["nixos-rebuild", "switch"],
                user: "root"
            });
        });

        t.test("sudo takes the user from the next argument or attached to the option", () => {
            for (const options of [["-u", "bob"], ["-ubob"], ["--user", "bob"], ["--user=bob"]])
                t.compare(sudo(["sudo", ...options, "ls"]), {
                    command: ["ls"],
                    user: "bob"
                });
        });

        t.test("sudo takes the user from the last of combined short options", () => {
            t.compare(sudo(["sudo", "-Eu", "bob", "ls"]), {
                command: ["ls"],
                user: "bob"
            });
        });

        t.test("sudo skips the values of its other options", () => {
            t.compare(sudo(["sudo", "-C", "3", "--chdir", "/tmp", "-gwheel", "ls"]), {
                command: ["ls"],
                user: "root"
            });
        });

        t.test("sudo skips options without a value", () => {
            t.compare(sudo(["sudo", "-E", "--preserve-env=PATH", "-k", "ls"]), {
                command: ["ls"],
                user: "root"
            });
        });

        t.test("sudo skips environment assignments before the command", () => {
            t.compare(sudo(["sudo", "TERMINFO=/tmp/terminfo", "-u", "bob", "ls"]), {
                command: ["ls"],
                user: "bob"
            });
        });

        t.test("assignments after the command and paths containing = belong to the command", () => {
            t.compare(sudo(["sudo", "env", "A=b"]), {
                command: ["env", "A=b"],
                user: "root"
            });
            t.compare(sudo(["sudo", "/tmp/a=b"]), {
                command: ["/tmp/a=b"],
                user: "root"
            });
        });

        t.test("-- and - end the options", () => {
            t.compare(sudo(["sudo", "--", "-u", "bob"]), {
                command: ["-u", "bob"],
                user: "root"
            });
            t.compare(sudo(["sudo", "-", "bob"]), {
                command: ["-", "bob"],
                user: "root"
            });
        });

        t.test("sudo without a command runs nothing", () => {
            t.compare(sudo(["sudo", "-v"]), null);
            t.compare(sudo(["sudo", "-u"]), null);
            t.compare(sudo(["sudo", "TERMINFO=/tmp/terminfo"]), null);
        });

        t.test("pkexec takes the user from --user", () => {
            t.compare(pkexec(["pkexec", "--user", "alice", "ls", "-l"]), {
                command: ["ls", "-l"],
                user: "alice"
            });
        });

        t.test("pkexec does not know sudo's options", () => {
            t.compare(pkexec(["pkexec", "-C", "3"]), {
                command: ["3"],
                user: "root"
            });
        });

        t.test("describes root as the super user", () => {
            t.compare(CommandLine.describeLaunch({
                command: ["ls"],
                user: "root"
            }), "Wants to run <b>ls</b> as the super user.");
        });

        t.test("quotes arguments containing whitespace", () => {
            t.compare(CommandLine.describeLaunch({
                command: ["sh", "-c", "echo hi"],
                user: "bob"
            }), "Wants to run <b>sh -c 'echo hi'</b> as bob.");
        });

        t.test("escapes HTML in the command and the user", () => {
            t.compare(CommandLine.describeLaunch({
                command: ["echo", "<i>&"],
                user: "<b>"
            }), "Wants to run <b>echo &lt;i&gt;&amp;</b> as &lt;b&gt;.");
        });

        t.test("the program name drops the directory and a login shell's dash", () => {
            t.compare(CommandLine.programName(["/run/current-system/sw/bin/sudo", "ls"]), "sudo");
            t.compare(CommandLine.programName(["-bash"]), "bash");
            t.compare(CommandLine.programName([]), "");
        });
    }
}
