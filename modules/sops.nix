{ config, lib, pkgs, ... }:
{
  sops = {
    defaultSopsFile = 
      if config.networking.hostName == "mishy-usb" 
      then ./../machines/mishy/secrets.yaml
      else ./../machines/${config.networking.hostName}/secrets.yaml;
    # The SSH host key unlocks this machine's secrets, so it has to be in place before the
    # first deploy. sops-nix can't convert this key type itself: SOPS_AGE_KEY_CMD does.
    age.sshKeyFile = lib.mkDefault "/etc/ssh/ssh_host_mldsa44_ed25519_key";
    environment.SOPS_AGE_KEY_CMD =
      "${lib.getExe (pkgs.callPackage ./ssh-to-age-pq { })} ${config.sops.age.sshKeyFile}";
  };
}
