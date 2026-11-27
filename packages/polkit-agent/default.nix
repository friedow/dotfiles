{ ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages.polkit-agent = pkgs.writeShellApplication {
        name = "polkit-agent";
        text = ''
          exec ${self'.packages.quickshell}/bin/quickshell --path ${./shell.qml} "$@"
        '';
      };
    };
}
