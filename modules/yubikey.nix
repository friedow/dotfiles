{
  flake.modules.nixos.yubikey =
    { pkgs, ... }:
    {
      security.pam.u2f.enable = true;
      security.pam.services.sshd.u2f.enable = false;

      # use `udevadm monitor --property` to get the ENV values
      services.udev.extraRules = ''
        ACTION=="remove",ENV{PRODUCT}=="1050/402/556",ENV{INTERFACE}=="3/0/0",RUN+="${pkgs.systemd}/bin/loginctl lock-sessions"
      '';
    };
}
