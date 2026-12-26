{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    ./home
    ./services/voice
    ./services/continuwuity.nix
    ./services/hermes
    ./services/home-assistant
    ./services/syncthing.nix
    ./services/epaper
    inputs.sops-nix.nixosModules.sops
    inputs.nix-index-database.nixosModules.nix-index
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/wifi/network-manager.nix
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

    "hermes.env" = {
      restartUnits = [ "hermes-agent.service" ];
    };
    # Read by hermes-agent ExecStartPre (root) into sops templates.
    "groq_api.key" = { owner = "ritiek"; };
    "elevenlabs_api.key" = { owner = "ritiek"; };
    "github.token" = { owner = "ritiek"; };
    "paperless.url" = { owner = "ritiek"; };
    "paperless_api.key" = { owner = "ritiek"; };
    "paperless_public.url" = { owner = "ritiek"; };
    "searx.url" = { owner = "ritiek"; };
    "opencode_api.key" = { owner = "ritiek"; };
  };

  networking.hostName = "radrubble";
  time.timeZone = "Asia/Kolkata";

  # TODO: Make adjustments and set this to false.
  nixpkgs.config.allowUnfree = true;

  # Hermes MCPs use pkgs.unstable.chromium (stable has no aarch64 cache).
  nixpkgs.overlays = [
    (final: _prev: {
      unstable = import inputs.unstable {
        inherit (final) system;
        config.allowUnfree = true;
      };
    })
  ];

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

    # users.restic.extraGroups = [
    #   "storage"
    #   "disk"
    # ];

    users.ritiek = {
      isNormalUser = true;
      password = "ff";
      # Keep user pipewire/wireplumber running without a login so Hermes can
      # play TTS on the Bluetooth speaker.
      linger = true;
      extraGroups = [
        "wheel"
        "hermes"
        "pipewire" # higher CPU priority for audio (this kernel refuses realtime)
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
      knownHosts = {
        "github.com".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
      };
    };

    # Bluetooth speaker output for Hermes TTS (pw-play as ritiek) and for the
    # other machines (see modules/bluetooth.nix).
    # Headless: socket activation never triggers without a login, so
    # wireplumber is started at boot (see wantedBy below + linger).
    pipewire = {
      enable = true;
      socketActivation = false;
      alsa.enable = true;
      pulse.enable = true;
      extraConfig.pipewire-pulse."50-network"."pulse.properties" = {
        "server.address" = [ "unix:native" "tcp:4713" ];
        "pulse.allow-module-loading" = false;
      };
      # Android phone, sending with the Roc Droid app. (Pairing it over Bluetooth
      # fails in the AIC8800 chip.) Plays silence while nothing is sent.
      extraConfig.pipewire."50-phone"."context.modules" = [
        {
          name = "libpipewire-module-roc-source";
          flags = [ "ifexists" "nofail" ];
          args = {
            "local.ip" = "0.0.0.0";
            "local.source.port" = 10001;
            "local.repair.port" = 10002;
            "local.control.port" = 10003;
            "fec.code" = "rs8m";
            "sess.latency.msec" = 200;
            "source.props" = {
              "node.name" = "phone";
              "node.description" = "Phone (Roc Droid)";
              "application.name" = "phone"; # key its volume is remembered by
              "media.class" = "Stream/Output/Audio";
              # Android sends at full level whatever its volume is, and the
              # speaker is at 100%. Linear, so this is 20%.
              "state.default-volume" = 0.008;
            };
          };
        }
      ];
      wireplumber = {
        enable = true;
        configPackages = [
          (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/10-bluetooth-seat-fix.conf" ''
            wireplumber.profiles = {
              main = {
                monitor.bluez.seat-monitoring = disabled
                support.logind = disabled
              }
            }
          '')
          (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/51-bluez-config.conf" ''
            monitor.bluez.properties = {
              bluez5.roles = [ a2dp_sink a2dp_source ]
              bluez5.codecs = [ sbc sbc_xq aac ]
              bluez5.auto-connect = [ a2dp_sink a2dp_source ]
            }
          '')
        ];
      };
    };
  };

  systemd.user.services.wireplumber.wantedBy = [ "default.target" ];
  systemd.user.services.pipewire-pulse.wantedBy = [ "default.target" ];
  networking.firewall.interfaces.tailscale0 = {
    allowedTCPPorts = [ 4713 ];
    allowedUDPPorts = [ 10001 10002 10003 ];
  };

  # Keep audio and the tailnet link carrying it in RAM: swapped out, tailscaled
  # froze for up to a second and the speaker dropped out. A reservation only
  # counts if every parent has it too, hence the slices.
  systemd.slices = {
    system.sliceConfig.MemoryLow = "64M";
    user.sliceConfig.MemoryLow = "64M";
    user-1000.sliceConfig.MemoryLow = "64M";
  };
  systemd.services.tailscaled.serviceConfig.MemoryLow = "64M";
  systemd.services."user@".serviceConfig.MemoryLow = "64M";
  systemd.user.slices.session.sliceConfig.MemoryLow = "64M";
  systemd.user.services.pipewire.serviceConfig.MemoryLow = "24M";
  systemd.user.services.pipewire-pulse.serviceConfig.MemoryLow = "24M";

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings.General = {
      Enable = "Source,Sink,Media,Socket";
      Experimental = true;
    };
  };

  programs = {
    nix-index-database.comma.enable = true;
    zsh.enable = true;
    # gnupg.agent.enable = true;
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

  # systemd-oomd runs by default but watches nothing unless these slices
  # are enabled. Root + system slice covers all system services (Jellyfin,
  # *arr stack, etc). DefaultMemoryPressureDurationSec requires pressure to
  # stay continuously above the limit (default 60%) for this long before
  # oomd kills the offending cgroup, so brief legitimate spikes are ignored
  # and only genuinely sustained thrashing (e.g. a stuck transcode) triggers it.
  # Must stay well under RuntimeWatchdogSec: a thrashing board freezes and
  # the watchdog reboots it long before a 1h window would ever elapse.
  systemd.oomd = {
    enableRootSlice = true;
    enableSystemSlice = true;
    settings.OOM.DefaultMemoryPressureDurationSec = "2min";
  };

  hardware.enableRedistributableFirmware = true;
  system.stateVersion = "24.11";
}
