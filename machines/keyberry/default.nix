{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    ./home
    inputs.sops-nix.nixosModules.sops
    inputs.nix-index-database.nixosModules.nix-index
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/attic-watch-store.nix
    ./../../modules/wifi/network-manager.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
    ./../../modules/journald.nix
    ./../../modules/memory-reserve.nix
    ./../../modules/netbird.nix
    ./../../modules/usbipd.nix
    ./../../modules/3proxy.nix
    ./../../modules/restic-server.nix
    ./gpio/dht22.nix
    ./services/psfree.nix
    ./services/frigate.nix
    ./printer.nix
  ];

  sops.secrets = {
    "ritiek.hashedpassword".neededForUsers = true;
    "syncthing.gui_password" = {};
    # "cameras.porch.rtsp" = {};
    # "rnixbld.id_ed25519" = {
    #   mode = "600";
    #   owner = "root";
    #   group = "nixbld";
    # };
  };

  networking.hostName = lib.mkForce "keyberry";
  time.timeZone = lib.mkDefault "Asia/Kolkata";

  nixpkgs.config.allowUnfree = false;

  # nix = {
  #   distributedBuilds = true;
  #   buildMachines = [
  #     {
  #       hostName = "pilab.lion-zebra.ts.net";
  #       systems = [ pkgs.stdenv.hostPlatform.system ];
  #       protocol = "ssh-ng";
  #       sshUser = "rnixbld";
  #       sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
  #       # Run on remote machine (make sure /etc/ssh/ssh_host_ed25519_key octal perms are set 600):
  #       # $ sudo ssh-keygen -f /etc/ssh/ssh_host_ed25519_key -y | awk '{print $1 " " $2}' | base64 -w0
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
  #       hostName = "radrubble.lion-zebra.ts.net";
  #       systems = [ pkgs.stdenv.hostPlatform.system ];
  #       protocol = "ssh-ng";
  #       sshUser = "rnixbld";
  #       sshKey = config.sops.secrets."rnixbld.id_ed25519".path;
  #       publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUJSRjdFcXYxUHJTQlBmQnFaenBLalBxUGZiSjhNc25qKzNFSFA4V2NweFYK";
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

    # users.restic.extraGroups = [
    #   "storage"
    #   "disk"
    # ];

    users.ritiek = {
      isNormalUser = true;
      hashedPasswordFile = config.sops.secrets."ritiek.hashedpassword".path;
      extraGroups = [
        "wheel"
        "video"
        "input"
        "render"
        "gpio"
        "adbusers"
        "i2c"
        "spi"
        "dialout"
        "scanner"
        "lp"
      ];
      openssh.authorizedKeys.keys = [
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAINmHZVbmzdVkoONuoeJhfIUDRvbhPeaSkhv0LXuNIyFfAAAAEXNzaDpyaXRpZWtAeXViaWth"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIHVwHXOotXjPLC/fXIEu/Xnc5ZiIwOKK4Amas/rb9/ZGAAAAEnNzaDpyaXRpZWtAeXViaWtrbw=="
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIAUVNBe5AkMEPT9fell8hjKrRh6CNaZBDNeBozB8TJseAAAAFHNzaDpyaXRpZWtAeXViaXNjdWl0"
        "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIEDg65I7F0cj4CFSbIlJ004zwq4IsxtAgyPlzFGXOUOUAAAAEnNzaDpyaXRpZWtAeXViaXNlYQ=="

        (builtins.readFile ./../../modules/paintball.id_mldsa44_ed25519.pub)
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

  environment.systemPackages = with pkgs; [
    dconf
    # mesa
    # libGL

    libgpiod
    i2c-tools
    mosquitto

    # The PS4 wakes from full power-off when its paired DS4 pages it over
    # Bluetooth, so borrow the DS4's address briefly and page the PS4.
    (writeShellApplication {
      name = "ps4-wake";
      runtimeInputs = [ bluez iputils ];
      text = ''
        # hci0 is re-registered after an address change and btmgmt exits 0
        # even on failure, so retry power on until it reports powered.
        use_addr() {
          btmgmt power off >/dev/null
          btmgmt public-addr "$1" >/dev/null
          for _ in $(seq 20); do
            btmgmt power on >/dev/null 2>&1
            [[ $(btmgmt info 2>/dev/null) == *"current settings: powered"* ]] && return
            sleep 0.25
          done
          echo "hci0 did not come back up as $1" >&2
          return 1
        }
        trap 'use_addr E4:5F:01:15:E9:A9' EXIT
        use_addr 84:30:95:02:28:35  # DS4
        for _ in 1 2 3 4 5; do
          l2ping -c 1 -t 5 28:3A:4D:B1:82:B2 >/dev/null 2>&1 && break  # PS4
        done
        use_addr E4:5F:01:15:E9:A9
        trap - EXIT
        echo "Paged PS4, waiting for it to boot..."
        for _ in $(seq 180); do
          ping -c 1 -W 1 10.13.37.2 >/dev/null 2>&1 && { echo "PS4 is up"; exit 0; }
        done
        echo "PS4 did not come up" >&2
        exit 1
      '';
    })
  ];

  programs = {
    nix-index-database.comma.enable = true;
    zsh.enable = true;
    # gnupg.agent.enable = true;
    # opencode's /terminal runs a prebuilt glibc opencode-pty binary.
    nix-ld.enable = true;
  };

  security = {
    sudo.enable = false;
    sudo-rs = {
      enable = true;
      wheelNeedsPassword = false;
    };
  };

  fonts = {
    fontDir.enable = true;
    packages = with pkgs; [
      cantarell-fonts
      material-design-icons
      noto-fonts

      nerd-fonts.fantasque-sans-mono
      nerd-fonts.inconsolata-go
      nerd-fonts.jetbrains-mono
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
      knownHosts = {
        "github.com".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
      };
    };

    tailscale.extraUpFlags = lib.mkAfter [
      "--advertise-routes=192.168.1.0/24,10.13.37.0/24"
    ];

    pulseaudio.enable = false;

    pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      wireplumber.enable = true;
      pulse.enable = true;
      jack.enable = true;
    };

    syncthing = {
      enable = true;
      openDefaultPorts = false;
      guiAddress = "127.0.0.1:8384";
      guiPasswordFile = "abc";
      # guiAddress = "0.0.0.0:8384";
      user = "root";
      # group = "root";
      settings = {
        devices = {
          pilab = {
            id = "4ZGXF3T-AU3D6ZJ-JO4UQYO-O6TD5VT-KXB5XAA-BFMWMI7-Y7BFEFK-TUAIEA3";
            autoAcceptFolders = true;
          };
          redmi-note-11 = {
            id = "DKK6FNQ-JCCB3XM-SD7G6RF-S22N4HW-OVRC35N-VICROEH-CMS6JCF-DY72SAJ";
            autoAcceptFolders = true;
          };
          clawsiecats = {
            id = "EQEUH35-SRGMYNH-CBPVSLD-SN6KMJ5-TBUYER5-722IZZA-IRZGJJL-TAYFLAX";
            autoAcceptFolders = true;
          };
        };
        folders.vaultwarden-exports = {
          enable = true;
          label = "Vaultwarden Exports";
          path = "/media/RESTIC_BACKUP/vaultwarden-exports";
          devices = [
            "pilab"
            "redmi-note-11"
            "clawsiecats"
          ];
          id = "epeoa-hjrkf";
          type = "receiveonly";
        };
      };
    };

    uptime-kuma = {
      enable = true;
      appriseSupport = false;
      settings = {
        HOST = "0.0.0.0";
        PORT = "3001";
        # FIXME: This results in a permission error during nixos-rebuild.
        # DATA_DIR = lib.mkForce "/root/uptime-kuma";
      };
    };

    pi400kb = {
      enable = true;
      keyboard.device = "/dev/input/by-path/platform-fd500000.pcie-pci-0000:01:00.0-usb-0:1.4:1.0-event-kbd";
      mouse.device = "/dev/input/by-path/platform-fd500000.pcie-pci-0000:01:00.0-usb-0:1.3:1.0-event-mouse";
    };

    nginx = {
      enable = true;
      # The config test fails while MagicDNS is down (e.g. tailscaled restarting
      # in the same switch), so wait for the upstream names to resolve first.
      preStart = ''
        for i in $(seq 60); do
          ${pkgs.getent}/bin/getent hosts chocomelt.lion-zebra.ts.net pilab.lion-zebra.ts.net >/dev/null && break
          sleep 1
        done
      '';
      virtualHosts."jellyfin-proxy" = {
        listen = [ { addr = "0.0.0.0"; port = 8096; } ];
        locations."/" = {
          proxyPass = "http://chocomelt.lion-zebra.ts.net:8096";
          proxyWebsockets = true;
          recommendedProxySettings = true;
        };
      };
      virtualHosts."n8n-proxy" = {
        listen = [ { addr = "0.0.0.0"; port = 5678; } ];
        locations."/" = {
          proxyPass = "http://pilab.lion-zebra.ts.net:5678";
          proxyWebsockets = true;
          recommendedProxySettings = true;
        };
      };
    };

  #   frigate = {
  #     enable = true;
  #     # Setting this to false as reading camera URLs from environment is flagged as invalid
  #     # by this option.
  #     checkConfig = false;
  #     hostname = "keyberry.lion-zebra.ts.net";
  #     settings = {
  #       version = "0.16-0";
  #       auth.enabled = false;
  #       # auth.reset_admin_password = true;
  #
  #       mqtt = {
  #         enabled = false;
  #       };
  #
  #       go2rtc = {
  #         streams = {
  #           porch = [
  #             "{FRIGATE_RTSP_SUBTYPE1}"
  #             "ffmpeg:camera.porch#audio=aac"
  #           ];
  #         };
  #       };
  #
  #       detectors = {
  #         cpu1 = {
  #           type = "cpu";
  #           num_threads = 3;
  #         };
  #       };
  #
  #       cameras = {
  #         porch = {
  #           ffmpeg = {
  #             input_args = "preset-rtsp-restream";
  #             output_args = {
  #               record = "preset-record-generic-audio-aac";
  #             };
  #             hwaccel_args = "preset-rpi-64-h264";
  #             inputs = [
  #               {
  #                 path = "{FRIGATE_RTSP_SUBTYPE0}";
  #                 roles = [ "record" ];
  #               }
  #               {
  #                 path = "{FRIGATE_RTSP_SUBTYPE1}";
  #                 roles = [ "audio" "detect" ];
  #               }
  #             ];
  #           };
  #           detect = {
  #             enabled = true;
  #             width = 1280;
  #             height = 720;
  #           };
  #           objects = {
  #             track = [ "person" ];
  #             filters.person.threshold = 0.7;
  #           };
  #         };
  #       };
  #
  #       audio.enabled = true;
  #       record.enabled = true;
  #       detect.enabled = true;
  #       ui.timezone = "Asia/Kolkata";
  #     };
  #   };

  };

  # systemd.services.frigate.serviceConfig = {
  #   EnvironmentFile = config.sops.templates."frigate-env".path;
  # };
  #
  # sops.templates."frigate-env" = {
  #   content = ''
  #     FRIGATE_RTSP_SUBTYPE0=${config.sops.placeholder."cameras.porch.rtsp"}&subtype=0
  #     FRIGATE_RTSP_SUBTYPE1=${config.sops.placeholder."cameras.porch.rtsp"}&subtype=1
  #   '';
  #   mode = "0400";
  #   owner = config.users.users.frigate.name;
  # };

  powerManagement.cpuFreqGovernor = "schedutil";
  boot.kernelParams = [
    # glibc asks for huge pages by default on ARM since 2.43; without them
    # Frigate uses ~200MB less.
    "transparent_hugepage=never"
    # Per-allocation accounting for debugging the kernel, on by default in nixpkgs.
    "sysctl.vm.mem_profiling=never"
  ];

  zramSwap = {
    enable = true;
    memoryPercent = 200;
  };

  networking.firewall.allowedTCPPorts = [ 8096 5678 ];

  boot.tmp = {
    useTmpfs = false;
    cleanOnBoot = true;
  };

  systemd.settings.Manager.RuntimeWatchdogSec = "360s";

  hardware.enableRedistributableFirmware = true;
  # Canon CanoScan LiDE 100 (genesys backend)
  hardware.sane.enable = true;
  system.stateVersion = "24.11";
}
