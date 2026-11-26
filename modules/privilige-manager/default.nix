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
    in
    {
      security.polkit.enable = true;

      security.pam.services.polkit-1.rules.auth.u2f.settings = {
        cue = lib.mkForce true;
        cue_prompt = touchPrompt;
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
