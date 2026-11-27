{ ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      # interrupts PAM when the agent cancels, so a security key stops waiting for a touch
      packages.polkit = pkgs.polkit.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./agent-helper-hangup.patch ];
      });
    };
}
