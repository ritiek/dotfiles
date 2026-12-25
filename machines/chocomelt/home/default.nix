{ config, pkgs, inputs, everythingElsePath, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
  ];

  systemd.tmpfiles.settings."10-ssh"."/home/ritiek/.ssh/sops.id_mldsa44_ed25519" = {
    "C+" = {
      mode = "0600";
      user = "ritiek";
      argument = config.sops.age.sshKeyFile;
    };
  };

  home-manager = {
    useUserPackages = true;
    extraSpecialArgs = {
      inherit inputs everythingElsePath;
      hostName = config.networking.hostName;
    };

    users.ritiek = {
      imports = [
        ./ritiek
        inputs.sops-nix.homeManagerModule
      ];
    };

    users.root = {
      imports = [
        ./../../../modules/home/zsh
        ./../../../modules/home/neovim
      ];
      home.stateVersion = "24.11";
    };
  };
}
