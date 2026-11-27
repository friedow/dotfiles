.pragma library

// Options of the launchers whose command the dialog shows: `valueOptions` take a value, `userOptions` select the user
// the command runs as.

// see pkexec(1)
var pkexec = {
    valueOptions: ["-u", "--user"],
    userOptions: ["-u", "--user"],
};

// see sudo(8)
var sudo = {
    valueOptions: [
        "-a", "-C", "-c", "-D", "-g", "-h", "-p", "-R", "-r", "-T", "-t", "-U", "-u",
        "--auth-type", "--chdir", "--chroot", "--close-from", "--command-timeout", "--group", "--host",
        "--login-class", "--other-user", "--prompt", "--role", "--type", "--user",
    ],
    userOptions: ["-u", "--user"],
};

// login shells prefix argv[0] with a dash
function programName(argv) {
    return (argv[0] ?? "").split("/").pop().replace(/^-/, "");
}

function escapeHtml(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

// Splits the command line of a launcher like pkexec or sudo into the command it runs and the user it runs it as,
// skipping the launcher's own options. Returns null if it runs no command, e.g. `sudo -v`.
function parseLaunch(argv, launcher) {
    let user = "root";
    let i = 1;
    for (; i < argv.length; i++) {
        const arg = argv[i];
        if (arg === "--") {
            i++;
            break;
        }
        if (isEnvAssignment(arg))
            continue;
        if (!isOption(arg))
            break;

        const option = parseOption(arg, argv[i + 1], launcher.valueOptions);
        if (option.usesNext)
            i++;
        if (launcher.userOptions.includes(option.name) && option.value)
            user = option.value;
    }
    return i < argv.length ? { command: argv.slice(i), user } : null;
}

// StyledText for the result of parseLaunch, e.g. "Wants to run <b>nixos-rebuild switch</b> as the super user."
function describeLaunch(launch) {
    const command = launch.command.map(arg => /\s/.test(arg) ? `'${arg}'` : arg).join(" ");
    const user = launch.user === "root" ? "the super user" : escapeHtml(launch.user);
    return `Wants to run <b>${escapeHtml(command)}</b> as ${user}.`;
}

// sudo takes environment assignments among its options, e.g. kitty's shell integration runs `sudo TERMINFO=… …`;
// pkexec fails to find such a program before it asks polkit
function isEnvAssignment(arg) {
    return !arg.startsWith("-") && !arg.startsWith("/") && !arg.startsWith("=") && arg.includes("=");
}

function isOption(arg) {
    return arg.startsWith("-") && arg !== "-";
}

// Splits an option into its name and value. The value is attached (`--user=root`, `-uroot`) or the next argument
// (`--user root`, `-u root`); `usesNext` tells whether it is the latter. Short options may be combined, e.g.
// `-Eu root`, and the first one that takes a value takes the rest of the argument.
function parseOption(arg, next, valueOptions) {
    if (arg.startsWith("--")) {
        const separator = arg.indexOf("=");
        if (separator !== -1)
            return { name: arg.slice(0, separator), value: arg.slice(separator + 1), usesNext: false };
        if (valueOptions.includes(arg))
            return { name: arg, value: next, usesNext: true };
        return { name: arg, usesNext: false };
    }

    for (let j = 1; j < arg.length; j++) {
        const name = `-${arg[j]}`;
        if (!valueOptions.includes(name))
            continue;
        const attached = arg.slice(j + 1);
        if (attached === "")
            return { name, value: next, usesNext: true };
        return { name, value: attached, usesNext: false };
    }
    return { name: arg, usesNext: false };
}
