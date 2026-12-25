{ config, inputs, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
  ];

  systemd.tmpfiles.settings."10-ssh"."/home/ritiek/.ssh/sops.age-keys.txt" = {
    "C+" = {
      mode = "0600";
      user = "ritiek";
      argument = config.sops.age.keyFile;
    };
  };

  home-manager = {
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = {
      inherit inputs;
      hostName = config.networking.hostName;
    };
    users.ritiek.imports = [ ./ritiek ];
  };
}
