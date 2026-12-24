# airbook - MacBook Air M2, running off an external USB SSD (see hw-config.nix
# and README.md). A trimmed-down mishy: Niri, Noctalia, Ghostty, Zen, OpenCode.
{ config, pkgs, inputs, ... }:

{
  imports = [
    ./home
    inputs.nix-index-database.nixosModules.nix-index
    inputs.sops-nix.nixosModules.sops
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/ssh.nix
    ./../../modules/wifi/network-manager.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
  ];

  sops.secrets = {
    ritiek_password_hash.neededForUsers = true;
    # Shared 3proxy password, read locally by opencode-via / UPSTREAM_3PROXY.
    "3proxy.users".owner = "ritiek";
  };

  networking.hostName = "airbook";
  # wpa_supplicant can't do WPA3 on Apple's Broadcom chips.
  networking.networkmanager = {
    wifi.backend = "iwd";
    # Let NetworkManager connect the profiles from modules/wifi, iwd doesn't know them.
    settings.device."wifi.iwd.autoconnect" = false;
  };
  time.timeZone = "Asia/Kolkata";
  i18n.defaultLocale = "en_US.UTF-8";

  # Random UDP source port, same CGNAT reason as mishy.
  services.tailscale.port = 0;

  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [
    inputs.nur.overlays.default
    inputs.nixpkgs-wayland.overlay
  ];

  users = {
    defaultUserShell = pkgs.zsh;
    users.ritiek = {
      isNormalUser = true;
      description = "Ritiek Malhotra";
      hashedPasswordFile = config.sops.secrets."ritiek_password_hash".path;
      extraGroups = [
        "wheel"
        "video"
        "audio"
        "input"
      ];
      openssh.authorizedKeys.keys = [
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAINmHZVbmzdVkoONuoeJhfIUDRvbhPeaSkhv0LXuNIyFfAAAAEXNzaDpyaXRpZWtAeXViaWth"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIHVwHXOotXjPLC/fXIEu/Xnc5ZiIwOKK4Amas/rb9/ZGAAAAEnNzaDpyaXRpZWtAeXViaWtrbw=="
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIAUVNBe5AkMEPT9fell8hjKrRh6CNaZBDNeBozB8TJseAAAAFHNzaDpyaXRpZWtAeXViaXNjdWl0"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIEDg65I7F0cj4CFSbIlJ004zwq4IsxtAgyPlzFGXOUOUAAAAEnNzaDpyaXRpZWtAeXViaXNlYQ=="

        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC8R2qe15XyGUVQSHlPsDg6lE9ekfoB+qRA6jjw9pXD5"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG8pxSJhzTQav5ZHhaqDMy3zMcOBRyXdvNAE2gXM8y6h"
      ];
    };
  };

  environment.systemPackages = with pkgs; [
    git
    wget
    curl
    brightnessctl
    usbutils
    libnotify
    xhost
    xdg-utils
  ];

  hardware = {
    graphics.enable = true;
    bluetooth.enable = true;
    # For the XP-Pen Deco mini7: XP-Pen's own driver (programs.xppen on mishy) is x86_64 only.
    opentabletdriver.enable = true;
  };

  services = {
    openssh = {
      enable = true;
      startWhenNeeded = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
      };
    };
    upower.enable = true;
    udisks2.enable = true;

    # The power key defaults to poweroff, and suspend is off (see hw-config.nix).
    logind.settings.Login = {
      HandleLidSwitch = "ignore";
      HandlePowerKey = "ignore";
    };
  };

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    wlr.enable = true;
    config = {
      common.default = [ "hyprland" ];
      niri.default = [ "gtk" "hyprland" ];
    };
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-hyprland
    ];
  };

  programs = {
    nix-index-database.comma.enable = true;
    ssh.startAgent = true;
    dconf.enable = true;
    zsh.enable = true;
    # opencode's /terminal runs a prebuilt glibc opencode-pty binary.
    nix-ld.enable = true;
  };

  gtk.iconCache.enable = true;

  security = {
    sudo.enable = false;
    sudo-rs.enable = true;
    polkit.enable = true;
  };

  fonts = {
    fontDir.enable = true;
    packages = with pkgs; [
      cantarell-fonts
      material-design-icons
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji

      nerd-fonts.fantasque-sans-mono
      nerd-fonts.inconsolata-go
      nerd-fonts.jetbrains-mono
    ];
  };

  zramSwap = {
    enable = true;
    memoryPercent = 150;
  };

  boot.tmp.cleanOnBoot = true;

  # Force Wayland on all apps.
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    WAYLAND_DISPLAY = "wayland-1";
  };

  system.stateVersion = "26.11";
}
