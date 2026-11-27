# polkit-agent

A polkit authentication agent for Wayland, built with [Quickshell](https://quickshell.org).

Whenever a program asks polkit for permission (`pkexec`, `systemctl`, GNOME Disks, a firmware updater, …), the agent
opens a small floating dialog that tells you **who** is asking and **what** they want to do, then asks for your password
or a touch on your security key.

## Screenshots

|                                                                                      Password                                                                                       |                                                                                    Security key                                                                                    |                                                                                     Failed attempt                                                                                      |
| :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------: | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------: | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------: |
| <picture><source media="(prefers-color-scheme: dark)" srcset="screenshots/password-dark.png"><img src="screenshots/password-light.png" alt="Password prompt" width="300"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="screenshots/touch-dark.png"><img src="screenshots/touch-light.png" alt="YubiKey touch prompt" width="300"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="screenshots/failed-dark.png"><img src="screenshots/failed-light.png" alt="Failed password attempt" width="300"></picture> |

## Features

- **Shows the requesting program.** The dialog's title and icon come from the desktop entry of the process that requested
  the action. Processes without one, such as a shell, show the icon of their closest ancestor that has one, usually the
  terminal they run in.
- **Shows the command.** For `pkexec` (and `sudo`, see [below](#route-sudo-through-the-dialog)) the dialog shows the
  command that is about to run and the user it runs as, e.g. _Wants to run **nixos-rebuild switch** as the super user._
  Other requests show the message of the polkit action.
- **Passwords and security keys.** Password prompts come from `pam_unix`. When `pam_u2f` waits for a touch, the dialog
  shows a pulsing YubiKey instead of a password field.

## Usage

### Nix

The flake provides the agent as `packages.<system>.polkit-agent`. Try it in your running session:

```sh
nix run github:friedow/polkit-agent
```

Arguments are passed on to `quickshell`, e.g. `polkit-agent --verbose`.

To start it with your graphical session on NixOS, add the flake as an input and a systemd user service:

```nix
# flake.nix
{
  inputs.polkit-agent.url = "github:friedow/polkit-agent";
}
```

```nix
# configuration.nix
{
  inputs,
  lib,
  pkgs,
  ...
}: {
  security.polkit.enable = true;

  systemd.user.services.polkit-agent = {
    description = "polkit authentication agent";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];

    serviceConfig = {
      ExecStart = lib.getExe inputs.polkit-agent.packages.${pkgs.stdenv.hostPlatform.system}.polkit-agent;
      Restart = "on-failure";
      RestartSec = 1;
      TimeoutStopSec = 10;
    };
  };
}
```

### Without Nix

```sh
quickshell --path src
```

### Security keys

The agent recognizes that `pam_u2f` waits for a touch by its default cue, _Please touch the FIDO authenticator._
Enable the cue for polkit and keep the default `cue_prompt`:

```nix
{ lib, ... }:
{
  security.pam.u2f.enable = true;

  # the cue is off by default, so the generated rule needs a forced value
  security.pam.services.polkit-1.rules.auth.u2f.settings.cue = lib.mkForce true;
}
```

Outside NixOS, add `cue` to the `pam_u2f.so` line in `/etc/pam.d/polkit-1`.

### Route sudo through the dialog

`sudo` normally prompts for keys and the password in the terminal. To run sudo requests through the polkit agent you need
a custom polkit action and a `pam_exec` rule that runs `pkcheck` for it before the other `sudo` auth rules. Without a graphical
environment `sudo` falls back to its usual terminal-based prompts.

```nix
{
  config,
  lib,
  pkgs,
  ...
}:
let
  sudoAction = "org.friedow.sudo";

  sudoPolicy = pkgs.writeTextDir "share/polkit-1/actions/${sudoAction}.policy" ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
      "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <action id="${sudoAction}">
        <description>Run a command as another user with sudo</description>
        <message>Authentication is needed to run a command as the super user</message>
        <defaults>
          <allow_any>auth_admin</allow_any>
          <allow_inactive>auth_admin</allow_inactive>
          <allow_active>auth_admin</allow_active>
        </defaults>
      </action>
    </policyconfig>
  '';

  # pam_exec runs this as a child of sudo. sudo is setuid root, so the invoking user's uid is passed explicitly;
  # polkit would authorize a root subject without asking.
  sudoPolkitAuth = pkgs.writeShellScript "sudo-polkit-auth" ''
    set -eu
    uid=$(${pkgs.coreutils}/bin/id -u -- "$PAM_RUSER")
    # the fields after the command name in parentheses start at field 3; the start time is field 22
    stat=$(< "/proc/$PPID/stat")
    fields=(''${stat##*) })
    exec ${lib.getBin config.security.polkit.package}/bin/pkcheck \
      --action-id ${sudoAction} \
      --process "$PPID,''${fields[19]},$uid" \
      --allow-user-interaction
  '';
in
{
  environment.systemPackages = [ sudoPolicy ];

  security.pam.services.sudo.rules.auth.polkit-agent = {
    order = config.security.pam.services.sudo.rules.auth.unix.order - 10;
    control = "sufficient";
    modulePath = "${config.security.pam.package}/lib/security/pam_exec.so";
    args = [
      "quiet"
      "${sudoPolkitAuth}"
    ];
  };
}
```

If `sudo` also uses `pam_u2f`, order the rule before it instead, e.g.
`config.security.pam.services.sudo.rules.auth.u2f.order - 10`.

## Development

The tests in `tests/` run in Quickshell without a display. They cover parsing the command lines of `sudo` and
`pkexec`, finding the requester in `/proc` of processes the check starts, and the state of the dialog for a mock
request. A second check renders the screenshots, with the fingerprint's pulse and the cursor's blinking stopped, and
compares them byte for byte with the ones in `screenshots/`. Run both with:

```sh
nix flake check
```

When the screenshot check fails because the dialog's look changed on purpose, or because an update of Qt or the font
changed how it renders, render the screenshots again and replace the ones in `screenshots/`:

```sh
nix build .#polkit-agent-screenshots
install -m 644 result/* screenshots/
```
