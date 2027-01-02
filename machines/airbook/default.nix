# airbook - MacBook Air M2, running off an external USB SSD (see hw-config.nix
# and README.md). Follows mishy, minus what has no aarch64 build or needs its hardware.
{ config, lib, pkgs, inputs, ... }:

let
  propnixPrefix = inputs.propnix.legacyPackages.aarch64-linux.prefixLower;
  # propnix's shared prefix was built without a gamepad attached, so
  # winexinput.inf is missing from its read-only driverstore and plugplay
  # fails when a controller appears at runtime. Add the driver package.
  winexinputDriver = pkgs.runCommandLocal "winexinput-driverstore" { } ''
    install -Dm444 ${propnixPrefix}/drive_c/windows/inf/winexinput.inf \
      $out/winexinput.inf_1/winexinput.inf
  '';
  # Outer Wilds (pre-extracted Windows Unity build) isn't in propnix's game
  # catalogue, so build it with mkApp directly, same local-payload pattern.
  outerWildsBase = ((inputs.propnix.legacyPackages.aarch64-linux.mkApp (
    { config, lib, ... }:
    {
      pname = "outer-wilds";
      appid = "outer-wilds";
      name = "Outer Wilds";
      online = false;
      fetcher = "gog";
      emulatedPlatform = "x86_64-windows";
      exe = "OuterWilds.exe";
      saveBinds = [
        {
          src = "$PROPNIX_SAVE_DIR/$PROPNIX_APPID";
          dst = "AppData/LocalLow/Mobius Digital/Outer Wilds";
        }
      ];
      # Unity 2019.4's Mono needs a writable Managed dir (Iron Lung/KSP pattern).
      wine.mounts."drive_c/game/OuterWilds_Data/Managed" = {
        seed = "${lib.head config.payloads}/OuterWilds_Data/Managed";
      };
      wine.mounts."drive_c/windows/system32/driverstore/filerepository" = {
        type = "overlay";
        lower = "${winexinputDriver}:${propnixPrefix}/drive_c/windows/system32/driverstore/filerepository";
        readOnly = true;
        skeleton = null;
      };
      # winebus's SDL backend queues one report per axis event, so a 1 kHz
      # pad falls behind until inputs stick; the udev backend is synchronous.
      wine.systemReg."System\\CurrentControlSet\\Services\\winebus"."Enable SDL" = {
        value = "0";
        type = "REG_DWORD";
        reason = "Use the udev evdev input backend instead of SDL, whose unbounded report queue makes a high-poll-rate pad lag/stick.";
      };
      # udev input would otherwise expose the laptop keyboard too, which
      # Unity's InputSystem crashes on; prefer hidraw (unreadable here) to skip it.
      wine.systemReg."System\\CurrentControlSet\\Services\\winebus\\Devices\\05ac/0351"."Hidraw" = {
        value = "1";
        type = "REG_DWORD";
        reason = "Ignore the udev evdev duplicate of the Apple MTP keyboard; only the gamepad should come through the udev backend.";
      };
      # The physical pad's IDs aren't in winebus's XInput list; ignore it and
      # use the xpad-bridge virtual Xbox 360 pad instead.
      wine.systemReg."System\\CurrentControlSet\\Services\\winebus\\Devices\\20d6/2015"."Hidraw" = {
        value = "1";
        type = "REG_DWORD";
        reason = "Hide the physical Generic X-Box pad from winebus; xpad-bridge presents it as a standard 045e:028e pad.";
      };
    }
  )).apply {
    payloads = [ "/home/ritiek/games/outer-wilds" ];
    icon.auto = false;
  });
  # 1600x900 at 60 fps by default; still overridable from the shell.
  outerWilds = pkgs.symlinkJoin {
    name = "outer-wilds";
    paths = [ outerWildsBase ];
    postBuild = ''
      rm "$out/bin/outer-wilds"
      cat > "$out/bin/outer-wilds" <<'EOF'
      #!${pkgs.runtimeShell}
      export PROPNIX_WIDTH="''${PROPNIX_WIDTH:-1600}"
      export PROPNIX_HEIGHT="''${PROPNIX_HEIGHT:-900}"
      export PROPNIX_FPS="''${PROPNIX_FPS:-60}"
      exec ${outerWildsBase}/bin/outer-wilds "$@"
      EOF
      chmod +x "$out/bin/outer-wilds"
    '';
  };
in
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
      openssh.authorizedKeys.keys = config.sshPublicKeys.users.ritiek;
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

    outerWilds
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
    memoryPercent = 200;
  };

  boot.tmp.cleanOnBoot = true;
  # joydev exposes js* nodes that winebus's udev backend mis-parses as evdev.
  boot.blacklistedKernelModules = [ "joydev" ];
  boot.kernelModules = [ "uinput" ];

  # Present the controller as a standard Xbox 360 pad to winebus.
  systemd.services.xpad-bridge = {
    description = "Relay Xbox pad to a virtual Xbox 360 pad for propnix";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 ${./xpad-bridge.py}";
      Restart = "always";
      RestartSec = 1;
    };
  };

  # A reset by the watchdog starts macOS, the default startup system.
  systemd.settings.Manager.RuntimeWatchdogSec = 360;

  # Force Wayland on all apps.
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    WAYLAND_DISPLAY = "wayland-1";
  };

  system.stateVersion = "26.11";
}
