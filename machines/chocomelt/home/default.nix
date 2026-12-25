{ config, pkgs, inputs, everythingElsePath, ... }:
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
