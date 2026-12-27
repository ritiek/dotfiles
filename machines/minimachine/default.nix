{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    inputs.sops-nix.nixosModules.sops
    ./home
    ./minimal.nix
    ./../../modules/sops.nix
    ./../../modules/ssh.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
    ./../../modules/journald.nix
    ./../../modules/netbird.nix
    ./../../modules/usbipd.nix
  ];

  networking.hostName = lib.mkDefault "minimachine";
  time.timeZone = lib.mkDefault "Asia/Kolkata";

  # Shared 3proxy password, read locally by opencode-via / UPSTREAM_3PROXY.
  sops.secrets."3proxy.users".owner = "ritiek";

  nixpkgs.config.allowUnsupportedSystem = true;

  nix = {
    distributedBuilds = true;
    buildMachines = [{
      hostName = "mishy.lion-zebra.ts.net";
      system = "x86_64-linux";
      protocol = "ssh";
      sshUser = "ritiek";
      maxJobs = 8;
      speedFactor = 5;
      # NOTE: mishy does not register armv6l-linux under boot.binfmt.emulatedSystems
      # (see machines/mishy/default.nix), so it can't actually satisfy
      # gccarch-armv6kz — don't advertise it here or distributed builds
      # requiring it will get routed to mishy and fail.
      supportedFeatures = [ "nixos-test" "benchmark" "big-parallel" "kvm" ];
    }];
  };

  users = {
    defaultUserShell = pkgs.zsh;
    mutableUsers = false;

    users.root.password = "raspberry";

    users.ritiek = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
      openssh.authorizedKeys.keys = config.sshPublicKeys.users.ritiekWithLegacy;
      packages = [
        inputs.home-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
  };

  services = {
    openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
      };
    };
  };

  programs = {
    zsh.enable = true;
  };

  security = {
    sudo.enable = false;
    sudo-rs = {
      enable = true;
      wheelNeedsPassword = false;
    };
  };

  zramSwap = {
    enable = true;
    memoryPercent = lib.mkDefault 500;
  };

  boot.tmp = {
    useTmpfs = false;
    cleanOnBoot = true;
  };

  documentation = {
    enable = false;
    man.enable = false;
    doc.enable = false;
    dev.enable = false;
    info.enable = false;
    nixos.enable = false;
  };

  system.stateVersion = "25.05";
}
