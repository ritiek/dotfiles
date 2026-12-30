{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    ./home
    ./services/nixarr.nix
    # The configs it synced live on pilab now, where lsyncd copies them.
    # ./services/syncthing.nix
    ./services/frigate.nix
    inputs.sops-nix.nixosModules.sops
    inputs.nix-index-database.nixosModules.nix-index
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/ssh.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
    ./../../modules/journald.nix
    ./../../modules/netbird.nix
    ./../../modules/usbipd.nix
  ];

  sops.secrets = {
    # Shared 3proxy password, read locally by opencode-via / UPSTREAM_3PROXY.
    "3proxy.users".owner = "ritiek";
    # "rnixbld.id_ed25519" = {
    #   mode = "600";
    #   owner = "root";
    #   group = "nixbld";
    # };
  };

  networking.hostName = "chocomelt";
  time.timeZone = "Asia/Kolkata";

  # TODO: Make adjustments and set this to false.
  nixpkgs.config.allowUnfree = true;

  # nix = {
  #   distributedBuilds = true;
  #   buildMachines = [
  #     {
  #       hostName = "pilab.lion-zebra.ts.net";
  #       systems = [ pkgs.stdenv.hostPlatform.system ];
  #       protocol = "ssh-ng";
  #       sshUser = "rnixbld";
  #       sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
  #       publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSVBCT1IvaGthQzM4YlhZcGZ5RURXaUJMSUF6TnJ2WldUS2ZDb3lDOHNVMFEK";
  #       maxJobs = 4;
  #       speedFactor = 3;
  #       supportedFeatures = [
  #         "nixos-test"
  #         "benchmark"
  #         "big-parallel"
  #         "kvm"
  #       ];
  #     }
  #     {
  #       hostName = "keyberry.lion-zebra.ts.net";
  #       systems = [ pkgs.stdenv.hostPlatform.system ];
  #       protocol = "ssh-ng";
  #       sshUser = "rnixbld";
  #       sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
  #       publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSU93TTJ6N0JENWhrbGJSZURkT056OStOQUh5TVdtMmY1dHhKMlhDZTA2dXUK";
  #       maxJobs = 4;
  #       speedFactor = 1;
  #       supportedFeatures = [
  #         "nixos-test"
  #         "benchmark"
  #         "big-parallel"
  #         "kvm"
  #       ];
  #     }
  #     {
  #       hostName = "zerostash.lion-zebra.ts.net";
  #       systems = [ pkgs.stdenv.hostPlatform.system ];
  #       protocol = "ssh-ng";
  #       sshUser = "rnixbld";
  #       sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
  #       publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSU0rdjFsZVJwVGR5SGxNSlFsWStLZ1NnUHVSZlUwRzNWdG1hQ0pOeGpBbWwK";
  #       maxJobs = 4;
  #       speedFactor = 1;
  #       supportedFeatures = [
  #         "nixos-test"
  #         "benchmark"
  #         "big-parallel"
  #         "kvm"
  #       ];
  #     }
  #   ];
  # };

  users = {
    defaultUserShell = pkgs.zsh;
    mutableUsers = false;

    users.ritiek = {
      isNormalUser = true;
      # Starts OpenChamber (modules/home/openchamber/server.nix) at boot.
      linger = true;
      password = "ff";
      extraGroups = [
        "wheel"
      ];
      openssh.authorizedKeys.keys = config.sshPublicKeys.users.ritiek ++ [
        # Home Assistant's Homelab tile on radrubble: only reports the mount.
        # /proc/mounts, since mountpoint(1) hangs on the NFS mount while pilab is away.
        ''restrict,command="/run/current-system/sw/bin/grep -q ' /media/EVERYTHING_ELSE ' /proc/mounts && echo true || echo false" ${config.sshPublicKeys.services.homelabTrigger}''
      ];
      packages = [
        inputs.home-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };

    # users.rnixbld = {
    #   isSystemUser = true;
    #   group = "users";
    #   shell = pkgs.bash;
    #   openssh.authorizedKeys.keys = [
    #     "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHPlUpYpBOffFgrMAViDxiTCrVCRP6wQIFWd7/KiNkV2"
    #   ];
    # };
  };

  environment = {
    systemPackages = with pkgs; [
      coreutils
      systemd
      dconf
      wget
      curl
      usbutils
    ];
  };

  services = {
    fstrim = {
      enable = true;
      interval = "weekly";
    };

    openssh = {
      enable = true;
      startWhenNeeded = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
      };
    };
  };

  programs = {
    nix-index-database.comma.enable = true;
    zsh.enable = true;
  };

  security = {
    sudo.enable = false;
    sudo-rs = {
      enable = true;
      wheelNeedsPassword = false;
    };
  };

  powerManagement.cpuFreqGovernor = "schedutil";
  zramSwap = {
    enable = true;
    memoryPercent = 200;
  };
  # zram swap is cheap, SD-card reads aren't: prefer compressing idle anon
  # pages over evicting code pages (python/.NET libs) that get re-read from
  # the SD card, which is what thrashed frigate + the media stack together.
  boot.kernel.sysctl = {
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
  };

  boot.tmp = {
    useTmpfs = false;
    cleanOnBoot = true;
  };

  systemd.settings.Manager.RuntimeWatchdogSec = "360s";

  # No oomd: a thrashing board freezes and RuntimeWatchdogSec reboots it.
  systemd.oomd.enable = false;

  hardware.enableRedistributableFirmware = true;
  system.stateVersion = "24.11";
}
