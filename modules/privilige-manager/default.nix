{
  flake.modules.nixos.privilige-manager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # pam_u2f sends this while waiting for a touch; the agent shows it and switches to the YubiKey image on it
      touchPrompt = "Touch your YubiKey to allow this.";

      inherit (config.stylix) fonts opacity;

      # exposes the polkit request details (subject and caller pid) to QML
      quickshell = pkgs.quickshell.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./quickshell-polkit-details.patch ];
      });

      agent = pkgs.replaceVars ./shell.qml {
        inherit (config.lib.stylix.colors.withHashtag)
          base00
          base01
          base02
          base03
          base05
          base08
          base0A
          base0D
          ;
        inherit touchPrompt;
        fontFamily = fonts.sansSerif.name;
        fontSize = toString fonts.sizes.applications;
        opacity = toString opacity.popups;
      };

      # sudo authenticates through polkit, so it shows the agent's dialog instead of prompting in the terminal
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

      # pam_exec runs this as a child of sudo and asks polkit to authorize sudo. sudo is setuid root, so the
      # invoking user's uid is passed explicitly; polkit would authorize a root subject without asking.
      # Without an agent (ssh, console) or when the dialog is dismissed, sudo falls back to its terminal prompts.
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
      security.polkit.enable = true;
      # interrupts PAM when the agent cancels, so a security key stops waiting for a touch
      security.polkit.package = pkgs.polkit.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./polkit-agent-helper-hangup.patch ];
      });

      security.pam.services.polkit-1.rules.auth.u2f.settings = {
        cue = lib.mkForce true;
        cue_prompt = touchPrompt;
      };

      environment.systemPackages = [ sudoPolicy ];

      security.pam.services.sudo.rules.auth.polkit-agent = {
        order = config.security.pam.services.sudo.rules.auth.u2f.order - 10;
        control = "sufficient";
        modulePath = "${config.security.pam.package}/lib/security/pam_exec.so";
        args = [
          "quiet"
          "${sudoPolkitAuth}"
        ];
      };

      home-manager.users.christian.systemd.user.services.polkit-agent = {
        Unit = {
          After = [ "graphical-session.target" ];
          Description = "polkit authentication agent";
          PartOf = [ "graphical-session.target" ];
        };

        Service = {
          ExecStart = "${quickshell}/bin/quickshell --path ${agent}";
          Restart = "on-failure";
          RestartSec = 1;
          TimeoutStopSec = 10;
          Type = "simple";
        };

        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
}
