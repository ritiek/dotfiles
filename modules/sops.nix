{ config, lib, ... }:
{
  sops = {
    defaultSopsFile = 
      if config.networking.hostName == "mishy-usb" 
      then ./../machines/mishy/secrets.yaml
      else ./../machines/${config.networking.hostName}/secrets.yaml;
    age = {
      # Post-quantum key (`age-keygen`), kept in rbw as "AGE PQ (<host>)". Activation
      # fails if it is missing, so put it in place before the first deploy.
      keyFile = lib.mkDefault "/var/lib/sops-nix/key.txt";
      # Defaults to the SSH host key, which is no longer a recipient.
      sshKeyPaths = [ ];
    };
  };
}
