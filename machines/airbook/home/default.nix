{ config, inputs, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
  ];

  systemd.tmpfiles.settings."10-ssh" = {
    # C+ below creates a missing ~/.ssh as root:root and HM can't link into it.
    "/home/ritiek/.ssh".d = {
      mode = "0700";
      user = "ritiek";
      group = "users";
    };
    "/home/ritiek/.ssh/sops.id_mldsa44_ed25519"."C+" = {
      mode = "0600";
      user = "ritiek";
      argument = config.sops.age.sshKeyFile;
    };
  };

  home-manager = {
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = {
      inherit inputs;
      hostName = config.networking.hostName;
    };

    users.ritiek = {
      imports = [
        ./ritiek
      ];
    };

    users.root = {
      imports = [
        ./../../../modules/home/zsh
        ./../../../modules/home/neovim
      ];
      home.stateVersion = "26.11";
    };
  };
}
