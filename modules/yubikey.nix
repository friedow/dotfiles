{ self, ... }:
{
  flake.modules.nixos.yubikey =
    { pkgs, ... }:
    {
      # the NixOS PAM rules refer to pkgs.pam_u2f
      nixpkgs.overlays = [ (_: _: { pam_u2f = self.packages.x86_64-linux.pam-u2f; }) ];

      security.pam.u2f.enable = true;
      security.pam.services.sshd.u2f.enable = false;

      # use `udevadm monitor --property` to get the ENV values
      services.udev.extraRules = ''
        ACTION=="remove",ENV{PRODUCT}=="1050/402/556",ENV{INTERFACE}=="3/0/0",RUN+="${pkgs.systemd}/bin/loginctl lock-sessions"
      '';
    };
}
