import QtQuick
import Quickshell
import Quickshell.Io
import "commandline.js" as CommandLine

// Finds the program that requested a polkit action and, for pkexec and sudo, the command it wants to run.
Scope {
    // how far findIcon() walks up the process tree
    readonly property int maxIconDepth: 8

    // Returns { name, icon, launch } for the request of the flow, see CommandLine.parseLaunch() for launch.
    function lookup(flow) {
        const subjectPid = flow?.details["polkit.subject-pid"] ?? "";
        const subject = readArgv(subjectPid);
        const caller = readArgv(flow?.details["polkit.caller-pid"] ?? "");

        let requesterPid = subjectPid;
        let launch = null;
        if (CommandLine.programName(caller) === "pkexec") {
            // pkexec makes the process that ran it the subject, e.g. the shell
            launch = CommandLine.parseLaunch(caller, CommandLine.pkexec);
        } else if (CommandLine.programName(subject) === "sudo") {
            // sudo asks polkit through pam_exec with itself as the subject, see "Route sudo through the dialog" in the
            // README
            requesterPid = parentPid(subjectPid);
            launch = CommandLine.parseLaunch(subject, CommandLine.sudo);
        }

        const requester = readArgv(requesterPid);
        return {
            name: desktopEntry(requester)?.name || CommandLine.programName(requester),
            icon: findIcon(requesterPid),
            launch
        };
    }

    // empty if the process is gone
    function readProc(pid, file) {
        // an empty pid would read /proc/<file>, e.g. the kernel's command line instead of a process's
        if (!pid)
            return "";
        proc.path = `/proc/${pid}/${file}`;
        return proc.text();
    }

    // arguments in /proc/<pid>/cmdline are terminated by NUL
    function readArgv(pid) {
        const cmdline = readProc(pid, "cmdline");
        return cmdline === "" ? [] : cmdline.replace(/\0$/, "").split("\0");
    }

    // the command name in parentheses may contain spaces, the parent pid is the second field after it
    function parentPid(pid) {
        const stat = readProc(pid, "stat");
        return stat === "" ? "" : stat.slice(stat.lastIndexOf(")") + 2).split(" ")[1];
    }

    function desktopEntry(argv) {
        const name = CommandLine.programName(argv);
        return name === "" ? null : DesktopEntries.heuristicLookup(name);
    }

    // icon of the process or of its closest ancestor that has one, e.g. the terminal a shell runs in
    function findIcon(pid) {
        // stops at the init system (pid 1) and its parent (pid 0)
        for (let depth = 0; depth < maxIconDepth && pid && pid !== "0" && pid !== "1"; depth++) {
            const source = iconSource(desktopEntry(readArgv(pid))?.icon ?? "");
            if (source !== "")
                return source;
            pid = parentPid(pid);
        }
        return "";
    }

    // desktop entries name an icon of the icon theme or give its absolute path
    function iconSource(icon) {
        if (icon === "")
            return "";
        if (icon.startsWith("/"))
            return `file://${icon}`;
        return Quickshell.iconPath(icon, true);
    }

    // reads synchronously, so that lookup() can return its result
    FileView {
        id: proc

        blockAllReads: true
        printErrors: false
    }
}
