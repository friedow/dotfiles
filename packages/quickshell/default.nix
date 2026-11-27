{ ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      # exposes the polkit request details (subject and caller pid) to QML
      packages.quickshell = pkgs.quickshell.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./polkit-details.patch ];
      });
    };
}
