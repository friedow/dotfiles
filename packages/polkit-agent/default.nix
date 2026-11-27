{ ... }:
{
  perSystem =
    { pkgs, self', ... }:
    let
      # the agent replaces the password field with a YubiKey when pam_u2f shows this while waiting for a touch;
      # pam_u2f has to be configured to show it with `cue cue_prompt=<touchPrompt>`
      touchPrompt = "Touch your YubiKey to allow this.";
    in
    {
      packages.polkit-agent = pkgs.writeShellApplication {
        name = "polkit-agent";
        text = ''
          exec ${self'.packages.quickshell}/bin/quickshell --path ${
            pkgs.replaceVars ./shell.qml { inherit touchPrompt; }
          } "$@"
        '';
        passthru = { inherit touchPrompt; };
      };
    };
}
