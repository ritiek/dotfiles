{ config, pkgs, hostName, ... }:
{
  imports = [
    ./gnupg.nix
  ];

  sops = {
    defaultSopsFile = 
      if hostName == "mishy-usb" 
      then ./../../machines/mishy/home/${config.home.username}/secrets.yaml
      else ./../../machines/${hostName}/home/${config.home.username}/secrets.yaml;
    age.keyFile = "${config.home.homeDirectory}/.ssh/sops.age-keys.txt";
  };

  home.packages = with pkgs; [
    sops
    ssh-to-age
    age-plugin-fido2-hmac
    gettext
  ];
}
