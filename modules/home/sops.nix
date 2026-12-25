{ config, lib, pkgs, hostName, ... }:
let
  ssh-to-age-pq = pkgs.callPackage ../ssh-to-age-pq { };
in
{
  imports = [
    ./gnupg.nix
  ];

  sops = {
    defaultSopsFile = 
      if hostName == "mishy-usb" 
      then ./../../machines/mishy/home/${config.home.username}/secrets.yaml
      else ./../../machines/${hostName}/home/${config.home.username}/secrets.yaml;
    # Copy of the SSH host key (machines/*/home/default.nix), see modules/sops.nix.
    age.sshKeyFile = "${config.home.homeDirectory}/.ssh/sops.id_mldsa44_ed25519";
    environment.SOPS_AGE_KEY_CMD = "${lib.getExe ssh-to-age-pq} ${config.sops.age.sshKeyFile}";
  };

  home.packages = with pkgs; [
    sops
    age
    ssh-to-age
    ssh-to-age-pq
    age-plugin-fido2-hmac
    gettext
  ];
}
