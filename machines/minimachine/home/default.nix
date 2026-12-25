{ pkgs, inputs, config, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
  ];

  environment.pathsToLink = [
    "/share/zsh"
    "/share/xdg-desktop-portal"
    "/share/applications"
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
      inherit inputs;
      hostName = config.networking.hostName;
    };

    sharedModules = [
      {
        nixpkgs.config.allowUnsupportedSystem = true;
      }
    ];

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
      home.stateVersion = "25.05";
    };
  };
}
