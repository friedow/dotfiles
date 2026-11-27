{ ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      # stops the key waiting for a touch when the wait is interrupted, e.g. by cancelling the polkit dialog
      packages.pam-u2f = pkgs.pam_u2f.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./cancel-on-signal.patch ];
      });
    };
}
