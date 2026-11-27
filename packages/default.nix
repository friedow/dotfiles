{ self, ... }:
{
  imports = [
    ./agents.nix
    ./firefox
    ./corne
    ./pam-u2f
    ./polkit
    ./polkit-agent
    ./quickshell
  ];

}
