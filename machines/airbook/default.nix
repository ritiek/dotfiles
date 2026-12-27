# airbook - MacBook Air M2, running off an external USB SSD (see hw-config.nix
# and README.md). Follows mishy, minus what has no aarch64 build or needs its hardware.
{ config, lib, pkgs, inputs, ... }:

{
  imports = [
    ./home
    inputs.nix-index-database.nixosModules.nix-index
    inputs.sops-nix.nixosModules.sops
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/attic-watch-store.nix
    ./../../modules/ssh.nix
    ./../../modules/yubico-pam.nix
    ./../../modules/usbip.nix
    ./../../modules/bluetooth.nix
    ./../../modules/sunshine.nix
    ./../../modules/wifi/network-manager.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
    ./../../modules/journald.nix
    ./../../modules/memory-reserve.nix
    ./../../modules/netbird.nix
    ./../../modules/3proxy.nix
    ./../../modules/bifrost-failover.nix
    inputs.propnix.nixosModules.propnix
  ];

  sops.secrets.ritiek_password_hash.neededForUsers = true;

  networking.hostName = "airbook";
  # This one goes on other people's Wi-Fi, so open the tailnet only.
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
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
        "dialout"
        "kvm"
        "docker"
      ];
      openssh.authorizedKeys.keys = [
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAINmHZVbmzdVkoONuoeJhfIUDRvbhPeaSkhv0LXuNIyFfAAAAEXNzaDpyaXRpZWtAeXViaWth"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIHVwHXOotXjPLC/fXIEu/Xnc5ZiIwOKK4Amas/rb9/ZGAAAAEnNzaDpyaXRpZWtAeXViaWtrbw=="
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIAUVNBe5AkMEPT9fell8hjKrRh6CNaZBDNeBozB8TJseAAAAFHNzaDpyaXRpZWtAeXViaXNjdWl0"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIEDg65I7F0cj4CFSbIlJ004zwq4IsxtAgyPlzFGXOUOUAAAAEnNzaDpyaXRpZWtAeXViaXNlYQ=="

        (builtins.readFile ./../../modules/paintball.id_mldsa44_ed25519.pub)
      ];
    };
  };

  environment.systemPackages = with pkgs; [
    git
    wget
    curl
    screen
    brightnessctl
    parted
    gparted
    xclip
    xhost
    xauth
    parallel
    libarchive
    xeyes
    netdiscover
    usbutils
    libnotify
    # Needed so the notification icon resolves correctly via icon-theme.cache
    yubikey-touch-detector
    lshw
    pv
    mesa-demos
    cpulimit
    xdg-utils

    inputs.rose-pine-hyprcursor.packages.${pkgs.stdenv.hostPlatform.system}.default

    # Local GOG offline installer extracted with innoextract into a plain host
    # path, so propnix neither needs a GOG login nor copies 27 GB into the store.
    (inputs.propnix.packages.aarch64-linux.skyrim-se.apply {
      payloads = [ "/home/ritiek/games/skyrim-se" ];
      icon.auto = false;
    })
  ];

  # No waydroid: the Asahi kernel is built without binder.
  virtualisation.docker.enable = true;

  hardware.graphics.enable = true;
  # For the XP-Pen Deco mini7: XP-Pen's own driver (programs.xppen on mishy) is x86_64 only.
  hardware.opentabletdriver.enable = true;

  services = {
    # Keep logs on disk to debug the random freezes. The default sync interval
    # of 5 minutes would lose the ones right before a freeze.
    journald.settings.Journal = {
      Storage = lib.mkForce "persistent";
      SystemMaxUse = "128M";
      SyncIntervalSec = "10s";
    };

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
        X11Forwarding = true;
      };
    };
    avahi.enable = true;
    pcscd.enable = true;
    blueman.enable = true;
    pipewire.jack.enable = true;
    upower.enable = true;
    udisks2.enable = true;
    propnix.enable = true;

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
    gnupg.agent.enable = true;
    dconf.enable = true;
    zsh.enable = true;
    traceroute.enable = true;
    gamemode = {
      enable = true;
      enableRenice = true;
    };
    yubikey-touch-detector = {
      enable = true;
      libnotify = true;
    };
    # opencode's /terminal runs a prebuilt glibc opencode-pty binary.
    nix-ld.enable = true;
  };

  gtk.iconCache.enable = true;

  # Disable blueman autostart for all users
  environment.etc."xdg/autostart/blueman.desktop" = lib.mkIf config.services.blueman.enable {
    text = ''
      [Desktop Entry]
      Type=Application
      Name=Blueman Applet
      Hidden=true
    '';
  };

  security = {
    sudo.enable = false;
    sudo-rs = {
      enable = true;
      # modules/yubico-pam.nix sets this to true.
      wheelNeedsPassword = lib.mkForce false;
    };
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

  boot.kernel.sysctl."vm.watermark_scale_factor" = 50; # 1% of 16GB is more than it needs

  zramSwap = {
    enable = true;
    memoryPercent = 150;
  };

  boot.tmp.cleanOnBoot = true;

  # A reset by the watchdog starts macOS, the default startup system.
  systemd.settings.Manager.RuntimeWatchdogSec = 360;

  # Force Wayland on all apps.
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    WAYLAND_DISPLAY = "wayland-1";
  };

  system.stateVersion = "26.11";
}
