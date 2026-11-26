{
  flake.modules.nixos.yubikey =
    { pkgs, ... }:
    {
      # stops the key waiting for a touch when the wait is interrupted, e.g. by cancelling the polkit dialog
      nixpkgs.overlays = [
        (_: prev: {
          pam_u2f = prev.pam_u2f.overrideAttrs (old: {
            patches = (old.patches or [ ]) ++ [ ./pam-u2f-cancel-on-signal.patch ];
          });
        })
      ];

      security.pam.u2f.enable = true;
      security.pam.services.sshd.u2f.enable = false;

      # use `udevadm monitor --property` to get the ENV values
      services.udev.extraRules = ''
        ACTION=="remove",ENV{PRODUCT}=="1050/402/556",ENV{INTERFACE}=="3/0/0",RUN+="${pkgs.systemd}/bin/loginctl lock-sessions"
      '';
    };
}
