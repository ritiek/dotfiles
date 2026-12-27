{ config, pkgs, lib, inputs, ... }:

let
  wifite-preconfig = pkgs.writeShellScriptBin "wifite-preconfig" ''
    ${pkgs.wifite2}/bin/wifite \
      -i $(ls /sys/class/net | grep -vE '^(lo|tailscale0|wlan0)$' | head -n 1) \
      -E $(iwgetid -r) \
      --wpa \
      --no-wps \
      --skip-crack \
      --no-pmkid \
      --showb \
      --allbands \
      --pillage 120 \
      --wpat 99999 \
      --wpadt 90 \
      --num-deauths 10 \
      --hs-dir handshakes

      # --clients-only
  '';
in
{
  imports = [
    inputs.sops-nix.nixosModules.sops
    # inputs.impermanence.nixosModules.impermanence
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/wifi/network-manager.nix
    ./../../modules/ssh.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
    ./../../modules/journald.nix
    ./../../modules/netbird.nix
  ];

  networking.hostName = "mangoshake";
  time.timeZone = "Asia/Kolkata";

  # environment.persistence."/nix/persist/system" = {
  #   enable = true; 
  #   hideMounts = true;
  #   directories = [
  #     "/var/lib/nixos"
  #   ];
  #   files = [
  #     "/etc/machine-id"
  #     "/etc/ssh/ssh_host_ed25519_key"
  #     "/etc/ssh/ssh_host_ed25519_key.pub"
  #     "/etc/ssh/ssh_host_rsa_key"
  #     "/etc/ssh/ssh_host_rsa_key.pub"
  #   ];
  # };

  # Disable sudo as we've no non-root users.
  security.sudo.enable = false;

  users = {
    mutableUsers = false;

    users.root = {
      openssh.authorizedKeys.keys = config.sshPublicKeys.users.ritiekWithLegacy;
      packages = with pkgs; [
        screen
        vim
        wifite2
        wifite-preconfig
      ];
    };
  };

  services.openssh = {
    enable = true;
    startWhenNeeded = true;
    settings = {
      PermitRootLogin = "yes";
      PasswordAuthentication = false;
    };
  };

  programs = {
    zsh.enable = true;
  };

  systemd.services.wifite = {
    enable = true;
    description = "Monitor WPA networks for handshakes.";
    path = [
      pkgs.screen
      wifite-preconfig
    ];
    wantedBy = [ "default.target" ];
    # after = [ "network-online.target" ];
    # wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "forking";
      WorkingDirectory = "/root";
      Environment = "PATH=$PATH:/run/current-system/sw/bin/";
      ExecStart = "${pkgs.screen}/bin/screen -dmS wifite -s ${wifite-preconfig}/bin/wifite-preconfig";
      Restart = "on-failure";
      RestartSec = 2;
      TimeoutStopSec = 60;
      # User = "root";
      # Group = "root";
    };
    # script = ''
    #   ${pkgs.screen}/bin/screen -dmS -s "${wifite-preconfig}/bin/wifite-preconfig";
    # '';
  };

  powerManagement.cpuFreqGovernor = "schedutil";
  zramSwap = {
    enable = true;
    memoryPercent = 200;
  };

  boot.tmp = {
    useTmpfs = true;
    cleanOnBoot = true;
  };

  systemd.settings.Manager.RuntimeWatchdogSec = 360;

  # Save storage space
  documentation = {
    enable = false;
    man.enable = false;
    doc.enable = false;
    dev.enable = false;
    info.enable = false;
    nixos.enable = false;
  };

  hardware.enableRedistributableFirmware = true;
  system.stateVersion = "24.11";
}
