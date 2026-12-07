# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ config, lib, pkgs, modulesPath, options, inputs, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    inputs.nix-index-database.nixosModules.nix-index
    inputs.sops-nix.nixosModules.sops
    ./home
    ./graphics.nix
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/attic-watch-store.nix
    ./../../modules/ssh.nix
    ./../../modules/yubico-pam.nix
    ./../../modules/usbip.nix
    ./../../modules/sunshine.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
    ./../../modules/netbird.nix
    ./../../modules/3proxy.nix
    # ./../../modules/mullvad.nix
    # inputs.shabitica-nix.nixosModules."x86_64-linux".default
  ];

  # shabitica = {
  #   adminMailAddress = "ritiekmalhotra123@gmail.com";
  #   senderMailAddress = "ritiekmalhotra123@gmail.com";
  # };

  sops.secrets = {
    ritiek_password_hash = {};
    "rnixbld.id_ed25519" = {
      mode = "600";
      owner = "root";
      group = "nixbld";
    };
  };

  networking.hostName = "mishy";
  time.timeZone = "Asia/Kolkata";

  # Random UDP source port instead of the default 41641: mishy shares the house
  # CGNAT egress with alcove/radrubble, and a fixed 41641 mapping wedges hole
  # punching (see the incident note in machines/pilab/default.nix).
  services.tailscale.port = 0;

  # TODO: Make adjustments and set this to false.
  nixpkgs.config.allowUnfree = true;

  nix = {
    distributedBuilds = true;
    buildMachines = [
      # {
      #   hostName = "clawsiecats.lion-zebra.ts.net";
      #   system = pkgs.stdenv.hostPlatform.system;
      #   protocol = "ssh-ng";
      #   sshUser = "rnixbld";
      #   sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
      #   publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUJkT0NlbFNRL3RqTVFBbTJMVUwydHJISFpqa2RuQnUxb1N0VDJGY1NSN3IK";
      #   maxJobs = 1;
      #   speedFactor = 1;
      #   supportedFeatures = [
      #     "nixos-test"
      #     "benchmark"
      #     "big-parallel"
      #     "kvm"
      #   ];
      # }
      # {
      #   hostName = "rig.lion-zebra.ts.net";
      #   systems = [ pkgs.stdenv.hostPlatform.system ];
      #   protocol = "ssh-ng";
      #   sshUser = "rnixbld";
      #   sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
      #   publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUl4Z2I5UlA1dkF3QXN4Rmk1LzV1QUQ3UnNkd2RYaC9GcERJeSt1Nm50Z0UK";
      #   maxJobs = 4;
      #   speedFactor = 1;
      #   supportedFeatures = [
      #     "nixos-test"
      #     "benchmark"
      #     "big-parallel"
      #     "kvm"
      #   ];
      # }
      # {
      #   hostName = "pilab.lion-zebra.ts.net";
      #   systems = [ "aarch64-linux" "armv6l-linux" ];
      #   protocol = "ssh-ng";
      #   sshUser = "rnixbld";
      #   sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
      #   publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSVBCT1IvaGthQzM4YlhZcGZ5RURXaUJMSUF6TnJ2WldUS2ZDb3lDOHNVMFEK";
      #   maxJobs = 4;
      #   speedFactor = 5;
      #   supportedFeatures = [
      #     "nixos-test"
      #     "benchmark"
      #     "big-parallel"
      #     "gccarch-armv6kz"
      #   ];
      # }
    ];
  };

  nixpkgs.overlays = [
    inputs.nur.overlays.default
    inputs.nixpkgs-wayland.overlay

    (final: _prev: {
      stable = import inputs.stable {
        inherit (final) system;
        config.allowUnfree = true;
      };
    })
    (final: _prev: {
      unstable = import inputs.unstable {
        inherit (final) system;
        config.allowUnfree = true;
      };
    })
    # (final: _prev: {
    #   local = import inputs.local {
    #     inherit (final) system;
    #     config.allowUnfree = true;
    #   };
    # })
  ];

  # Select internationalisation properties.
  i18n = {
    defaultLocale = "en_US.UTF-8";
    extraLocaleSettings = {
      LC_ADDRESS = "en_US.UTF-8";
      LC_IDENTIFICATION = "en_US.UTF-8";
      LC_MEASUREMENT = "en_US.UTF-8";
      LC_MONETARY = "en_US.UTF-8";
      LC_NAME = "en_US.UTF-8";
      LC_NUMERIC = "en_US.UTF-8";
      LC_PAPER = "en_US.UTF-8";
      LC_TELEPHONE = "en_US.UTF-8";
      LC_TIME = "en_US.UTF-8";
    };
  };

  # Enable networking
  networking = {
    networkmanager.enable = true;

    # Open ports in the firewall.
    # firewall.allowedTCPPorts = [ ... ];
    # firewall.allowedUDPPorts = [ ... ];
    # Or disable the firewall altogether.
    firewall.enable = false;

    # Configure network proxy if necessary
    # proxy.default = "http://user:password@proxy:port/";
    # proxy.noProxy = "127.0.0.1,localhost,internal.domain";

    # wireless = {
    #   enable = true;
    #   networks = {
    #     testing = {
    #       psk = "abcde";
    #     };
    #   };
    # };
  };

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users = {
    defaultUserShell = pkgs.zsh;
    # mutableUsers = false;

    users.root.password = "";

    users.ritiek = {
      isNormalUser = true;
      description = "Ritiek Malhotra";
      hashedPasswordFile = config.sops.secrets."ritiek_password_hash".path;
      extraGroups = [
        # "networkmanager"
        "wheel"
        "video"
        "audio"
        "input"
        "dialout"
        "polkituser"
        # "users"
        "plugdev"
        "kvm"
        "adbusers"
        "docker"
      ];
      openssh.authorizedKeys.keys = [
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAINmHZVbmzdVkoONuoeJhfIUDRvbhPeaSkhv0LXuNIyFfAAAAEXNzaDpyaXRpZWtAeXViaWth"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIHVwHXOotXjPLC/fXIEu/Xnc5ZiIwOKK4Amas/rb9/ZGAAAAEnNzaDpyaXRpZWtAeXViaWtrbw=="
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIAUVNBe5AkMEPT9fell8hjKrRh6CNaZBDNeBozB8TJseAAAAFHNzaDpyaXRpZWtAeXViaXNjdWl0"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIEDg65I7F0cj4CFSbIlJ004zwq4IsxtAgyPlzFGXOUOUAAAAEnNzaDpyaXRpZWtAeXViaXNlYQ=="

        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC8R2qe15XyGUVQSHlPsDg6lE9ekfoB+qRA6jjw9pXD5"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG8pxSJhzTQav5ZHhaqDMy3zMcOBRyXdvNAE2gXM8y6h"
      ];
      packages = [
        inputs.home-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
    groups.jellyfin = {};

    users.jellyfin = {
      isSystemUser = true;
      group = "jellyfin";
      uid = 4311;
      shell = pkgs.bash;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFjN848EiSTbrOTSy6DK8OViIKgR+c0xSSe99NAf7ic/"
      ];
      packages = with pkgs; [
        # Not using jellyfin-ffmpeg due to it not supporting overrides.
        # jellyfin-ffmpeg
        (ffmpeg-full.override {
          # Enable libfdk_aac (and potentially other codecs) needed by Jellyfin.
          withUnfree = true;
        })
      ];
    };

    users.rnixbld = {
      isSystemUser = true;
      group = "users";
      shell = pkgs.bash;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHPlUpYpBOffFgrMAViDxiTCrVCRP6wQIFWd7/KiNkV2"
      ];
    };
  };

  # List packages installed in system profile. To search, run:
  # $ nix search wget

  environment = {
    systemPackages = with pkgs; [
      # Flakes use Git to pull dependencies from data sources 
      coreutils
      systemd
      dconf
      wget
      curl
      screen
      # Replaced by Noctalia's OSD.
      # swayosd
      brightnessctl

      # Superseded by programs.ssh.startAgent = true;
      # keychain

      parted
      gparted
      xclip
      xhost
      xauth
      # helix
      parallel
      libarchive
      # android-tools

      xeyes
      netdiscover
      usbutils
      libnotify
      # Needed so the notification icon resolves correctly in swaync via icon-theme.cache
      yubikey-touch-detector
      lshw
      pv
      mesa-demos
      sof-firmware
      intel-gpu-tools
      cpulimit
      linuxPackages.usbip
      # docker-compose

      xdg-utils
      xdg-desktop-portal
      xdg-desktop-portal-hyprland

      inputs.rose-pine-hyprcursor.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];

    # variables.EDITOR = "nvim";
  };

  virtualisation = {
    docker.enable = true;
    waydroid.enable = true;
  };

  # Replaced by Noctalia's OSD.
  # systemd = {
  #   services = {
  #     swayosd-libinput-backend = {
  #       description = "swayosd-libinput-backend";
  #       enable = true;
  #       path = with pkgs; [
  #         coreutils
  #         swayosd
  #       ];
  #       script = ''
  #         ${pkgs.coreutils}/bin/sleep 30s;
  #         echo starting;
  #         sudo ${pkgs.swayosd}/bin/swayosd-libinput-backend;
  #       '';
  #       wantedBy = [ "graphical-session.target" ];
  #       # wants = [ "graphical-session.target" ];
  #       # after = [ "graphical-session.target" ];
  #       serviceConfig = {
  #         Type = "simple";
  #         Restart = "on-failure";
  #         RestartSec = 10;
  #         TimeoutStopSec = 60;
  #         User = "root";
  #         Group = "root";
  #       };
  #     };
  #   };
  # };

  # Enable sound with pipewire.
  # sound.enable = true;

  hardware = {
    bluetooth = {
      enable = true;
      powerOnBoot = true;
      settings = {
        General = {
          Enable = "Source,Sink,Media,Socket";
          Experimental = true;
        };
      };
    };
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
        X11Forwarding = true;
      };
    };
    pulseaudio.enable = false;
    dbus.enable = true;
    avahi.enable = true;
    # Smartcard
    pcscd = {
      enable = true;
      # plugins = with pkgs.pcsc; [
      #   pcsc-safenet
      # ];
    };

    # Enable CUPS to print documents.
    # printing.enable = true;

    # swayosd.enable = true;

    blueman.enable = true;

    upower.enable = true;

    logind = {
      # extraConfig = ''
      #   HandlePowerKey=suspend
      # '';
      settings.Login = {
        HandleLidSwitch = "ignore";
        HandlePowerKey = "suspend";
      };
    };

    pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      wireplumber = {
        enable = true;
        configPackages = [
          (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/51-bluez-config.conf" ''
            # Force the laptop to act ONLY as an A2DP source (audio output to
            # BT speakers/headphones). Combo devices (e.g. Tribit XSound Go)
            # advertise both A2DP source + HSP/HFP-AG; enabling the sink/HF/HS
            # roles lets bluez connect them as a "source/audio-gateway" first,
            # grabbing the single AVDTP transport and forcing the low-quality
            # HSP profile (8kHz mono) while the a2dp-sink connect fails with
            # "Device or resource busy". Restricting to a2dp_source avoids the
            # collision and yields high-fidelity stereo A2DP playback.
            # Tradeoff: no BT headset mic/calls (HSP/HFP), and this laptop
            # cannot act as a BT speaker for a phone.
            monitor.bluez.properties = {
              bluez5.roles = [ a2dp_source ]
              bluez5.codecs = [ sbc sbc_xq aac ]
              bluez5.auto-connect = [ a2dp_source ]
            }
          '')
        ];
      };
      pulse.enable = true;
      jack.enable = true;

      # use the example session manager (no others are packaged yet so this is enabled by default,
      # no need to redefine it in your config for now)
    };

    # xserver = {
    #   # Enable the X11 windowing system.
    #   enable = true;
    #
    #   # Enable the GNOME Desktop Environment.
    #   displayManager.gdm.enable = true;
    #   desktopManager.gnome.enable = true
    #
    #   # Enable KDE.
    #   displayManager.sddm.enable = true;
    #   desktopManager.plasma5.enable = true
    #
    #   # Enable touchpad support (enabled default in most desktopManager).
    #   libinput.enable = true;
    #
    #   # Configure keymap in X11
    #   layout = "us";
    #   xkbVariant = "";
    # };

    udev = {
      packages = with pkgs; [
        # swayosd
        # android-tools
      ];
      extraRules = ''
      #   # FIXME: Try getting ADB to work non-root users.
      #   SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", ATTR{idProduct}=="2e81", MODE="0666", GROUP="plugdev"
      #   # FIXME: Auto-lock screen on unplugging Yubikey.
      #   ACTION=="remove",\
      #    ENV{ID_BUS}=="usb",\
      #    ENV{ID_MODEL_ID}=="0402",\
      #    ENV{ID_VENDOR_ID}=="1050",\
      #    ENV{ID_VENDOR}=="Yubico",\
      #    RUN+="${pkgs.libnotify}/bin/notify-send locking"
      '';
      # # RUN+="${pkgs.procps} hyprlock || ${pkgs.unstable.hyprlock}/bin/hyprlock"
    };

    # Allows `calibre` to detect attached Kindle devices.
    udisks2.enable = true;
  };

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    wlr.enable = true;
    config = {
      common.default = [ "hyprland" ];
      hyprland.default = [ "gtk" "hyprland" ];
      niri.default = [ "gtk" "hyprland" ];
    };
    extraPortals = with pkgs; [
      xdg-desktop-portal-gtk
      xdg-desktop-portal-hyprland
      # xdg-desktop-portal-gnome
    ];
    # gtkUsePortal = true;
  };

  programs = {
    nix-index-database.comma.enable = true;
    ssh.startAgent = true;
    gnupg.agent = {
      enable = true;
      # pinentryPackage = lib.mkForce pkgs.pinentry-qt;
      # pinentryPackage = lib.mkForce pkgs.pinentry-gnome3;
      # enableSSHSupport = true;
    };

    # hyprland = {
    #   enable = true;
    #   # package = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.hyprland;
    #   # portalPackage = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.xdg-desktop-portal-hyprland;
    #   xwayland.enable = true;
    # };
    zsh.enable = true;
    traceroute.enable = true;

    nix-ld = {
      enable = true;
      libraries = with pkgs; [
        # Bombsquad Game.
        # Now installing these packages using Lutris in home-manager.
        # python312
        # SDL2
        # libvorbis
        # libGL
        # openal
        # stdenv.cc.cc
      ];
    };

    # Gamescope currently doesn't work:
    # https://github.com/NixOS/nixpkgs/issues/292620
    # gamescope = {
    #   enable = true;
    #   capSysNice = true;
    # };
    steam = {
      enable = true;
      # gamescopeSession.enable = true;
    };
    gamemode = {
      enable = true;
      enableRenice = true;
    };

    yubikey-touch-detector = {
      enable = true;
      libnotify = true;
    };

    xppen.enable = true;
  };

  # Needed for GTK apps (swaync) to resolve icon names from hicolor theme.
  # Without the cache, Gtk.IconTheme.has_icon() can't find icons installed
  # via environment.systemPackages (e.g. yubikey-touch-detector's icon).
  gtk.iconCache.enable = true;

  # Disable blueman autostart for all users
  environment.etc."xdg/autostart/blueman.desktop" = lib.mkIf config.services.blueman.enable {
    text = ''
      [Desktop Entry]
      Type=Application
      Name=Blueman Applet
      Comment=Bluetooth Manager
      Icon=blueman
      Exec=blueman-applet
      Terminal=false
      StartupNotify=false
      NoDisplay=true
      Hidden=true
    '';
  };

  security = {
    sudo.enable = false;
    sudo-rs.enable = true;

    rtkit.enable = true;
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
      # nerd-fonts.fira-code
      # nerd-fonts.noto
    ];
  };

  system = {
    # This value determines the NixOS release from which the default
    # settings for stateful data, like file locations and database versions
    # on your system were taken. It‘s perfectly fine and recommended to leave
    # this value at the release version of the first install of this system.
    # Before changing this value read the documentation for this option
    # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
    stateVersion = "23.11"; # Did you read the comment?
    autoUpgrade = {
      enable = false;
      channel = "https://nixos.org/channels/nixos-unstable";
      allowReboot = false;
    };
  };

  powerManagement.cpuFreqGovernor = "schedutil";
  zramSwap = {
    enable = true;
    memoryPercent = 150;
  };

  # boot.binfmt.emulatedSystems = [ "aarch64-linux" "armv6l-linux" ];
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  nix.settings = {
    # extra-platforms = [ "armv6l-linux" ];
    # system-features = [ "benchmark" "big-parallel" "kvm" "nixos-test" "gccarch-armv6kz" ];
    system-features = [ "benchmark" "big-parallel" "kvm" "nixos-test" ];
  };
  boot.tmp = {
    useTmpfs = false;
    cleanOnBoot = true;
  };

  systemd.settings.Manager.RuntimeWatchdogSec = 360;

  # Force Wayland on all apps.
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    WAYLAND_DISPLAY = "wayland-1";
  };
}
