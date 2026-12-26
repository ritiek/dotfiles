{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    inputs.sops-nix.nixosModules.sops
    inputs.nix-index-database.nixosModules.nix-index
    ./hw-config.nix
    ./home
    ./services-paths.nix
    ./services/restic.nix
    ./services/lsyncd.nix
    ./services/homelab-trigger.nix
    # ./services/attic.nix
    # ./services/paperless-ngx.nix
    ./../../modules/nix.nix
    ./../../modules/sops.nix
    ./../../modules/wifi/network-manager.nix
    ./../../modules/tailscale-controlplane.nix
    ./../../modules/net-tuning.nix
    ./../../modules/journald.nix
    ./../../modules/netbird.nix
    ./../../modules/attic-watch-store.nix
    ./../../modules/usbipd.nix
    ./../../modules/3proxy.nix
    # Generated using:
    # $ compose2nix --env_files=stack.env --include_env_files=true --check_systemd_mounts=true --auto_start=false --remove_volumes=true --runtime=docker
    ./compose/pihole
    ./compose/homepage.nix
    # ./compose/dashy.nix
    ./compose/immich
    ./compose/uptime-kuma.nix
    ./compose/tubearchivist
    ./compose/paperless-ngx
    ./compose/forgejo
    ./compose/vaultwarden
    ./compose/backvault
    ./compose/navidrome.nix
    ./compose/memos.nix
    ./compose/syncthing.nix
    ./compose/miniflux
    # ./compose/gotify.nix
    ./compose/mosquitto
    ./compose/frigate-notify
    ./compose/ntfy
    # ./compose/shiori
    ./compose/homebox.nix
    ./compose/grocy
    ./compose/changedetection
    ./compose/frigate
    ./compose/habitica
    ./compose/ollama-webui
    ./compose/pwpush
    ./compose/dawarich
    ./compose/rustdesk.nix
    ./compose/simplexchat
    # ./compose/filebrowser-quantum.nix
    ./compose/copyparty.nix
    ./compose/nitter.nix
    ./compose/mealie
    # ./compose/karakeep
    ./compose/n8n
    ./compose/transmission
    # The *arr stack, Jellyfin and qBittorrent run on chocomelt
    # (machines/chocomelt/services/nixarr.nix), against EVERYTHING_ELSE
    # mounted here. These must stay off: they'd open the same databases.
    # ./compose/qbittorrent.nix
    # ./compose/jellyfin.nix
    # ./compose/radarr.nix
    # ./compose/sonarr.nix
    # ./compose/bazarr.nix
    # ./compose/prowlarr.nix
    # ./compose/jellyseerr.nix
    ./compose/glances.nix
    ./compose/calibre-web-automated
    ./compose/calibre-web-automated-book-downloader.nix
    ./compose/audiobookshelf.nix
    ./compose/baikal.nix
    ./compose/qdrant
    ./compose/scriberr.nix
    ./compose/atuin
    ./compose/searxng.nix
    ./compose/invidious
    ./compose/redlib.nix
    ./compose/meshmonitor.nix
    ./compose/manyfold
    ./compose/linkding
    ./compose/open-archiver
    ./compose/meridian
    ./compose/bifrost
    ./compose/audiomuse
    ./compose/ryot
    ./compose/grampsweb.nix
    ./compose/readeck.nix
    ./compose/open-design
    # ./compose/kopia
  ];

  sops.secrets = {
    # "jitsi.htpasswd" = {
    #   owner = "nginx";
    # };
    "syncplay.password" = {
      restartUnits = [ "syncplay.service" ];
    };
    # "rnixbld.id_ed25519" = {
    #   mode = "600";
    #   owner = "root";
    #   group = "nixbld";
    # };
    "yubiluks.env" = {};
  };

  nixpkgs.config.allowUnfree = false;

  # nix = {
  #   distributedBuilds = true;
  #   buildMachines = [
  #     {
  #       hostName = "keyberry.lion-zebra.ts.net";
  #       system = pkgs.stdenv.hostPlatform.system;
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
  #       hostName = "radrubble.lion-zebra.ts.net";
  #       system = pkgs.stdenv.hostPlatform.system;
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
  #       system = pkgs.stdenv.hostPlatform.system;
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

  nixpkgs.overlays = [
    # (final: _prev: {
    #   nixpkgs-for-raspberry-pi-nix = import inputs.nixpkgs-for-raspberry-pi-nix {
    #     inherit (final) system;
    #     config.allowUnfree = true;
    #   };
    # })
    # XXX: Pin pipewire to nixpkgs-for-raspberry-pi-nix (last known good commit) for
    # now since it's been failing to build from master.
    # (final: prev: {
    #   pipewire = final.nixpkgs-for-raspberry-pi-nix.pipewire or prev.pipewire;
    #   gjs = final.nixpkgs-for-raspberry-pi-nix.gjs or prev.gjs;
    #   libsecret = final.nixpkgs-for-raspberry-pi-nix.libsecret or prev.libsecret;
    # })

     # (final: _prev: {
     #   stable = import inputs.stable {
     #     inherit (final) system;
     #     config.allowUnfree = true;
     #   };
     # })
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

  networking.hostName = "pilab";
  time.timeZone = "Asia/Kolkata";

  # Let tailscaled pick a random UDP source port instead of the default 41641.
  #
  # pilab shares one CGNAT egress (and one home router) with alcove, mishy and
  # radrubble, and all of them default to source port 41641. During the
  # incident this works around, the single tuple
  #   192.168.2.8:41641 -> 31.56.178.40:41641 (clawsiecats)
  # was dead for 36+ hours in BOTH directions (0/18 disco probes arrived;
  # crafted UDP 41641->41641 measured 0/5) while every other tuple from the
  # same host passed: 55555->41641 5/5 with the port preserved, and
  # 41641->3479 5/5 but rewritten to source 50278 -- i.e. something else had
  # claimed external 41641 and pilab's advertised endpoint
  # 43.243.83.220:41641 was invalid for this peer, so hole punching could
  # never converge and the pair sat on DERP (HTTPS/TCP relay; TCP-in-TCP
  # head-of-line blocking capped iperf3 at ~12 Mbit/s with stalls).
  #
  # The wedge is NOT a deterministic CGNAT port filter: 2.5h after the 41641
  # socket went quiet, the identical tuple passed 5/5 with the port preserved,
  # and a cold tailscaled start on 41641 then peered directly on the first
  # ping. Best-supported mechanism (tailscale/tailscale#18328, RFC 4787
  # REQ-6): a poisoned/stale upstream NAT mapping that disco's own
  # every-few-seconds retries kept refreshing forever -- it can only heal
  # while the source port is idle, which a fixed port never is. Note the
  # rewritten source port alone is harmless: alcove/mishy/radrubble all get
  # rewritten and still peer directly (disco pong reports the real endpoint).
  #
  # port = 0 sidesteps the whole class: a fresh random port per daemon start
  # avoids contending with three sibling devices for preferred external port
  # 41641, and any future wedge is escaped by a restart re-rolling the port.
  # With this, the direct path forms within seconds (~210ms RTT, ~47 Mbit/s
  # -- pilab's uplink ceiling). Same-LAN peers are unaffected.
  services.tailscale.port = 0;

  services.tailscale.extraUpFlags = lib.mkAfter [
    "--accept-routes"
    "--accept-dns=false"
  ];

  services.dnsmasq = {
    enable = true;
    settings = {
      server = [
        "/lion-zebra.ts.net/100.100.100.100"
        "/pihole/127.0.0.1#5335"
        "127.0.0.1#5335"
        "1.1.1.1"
      ];
      strict-order = true;
      # Don't read /etc/resolv.conf for upstream servers; we define them above.
      no-resolv = true;
      # Pass the real client IP to Pi-hole (EDNS0 ECS) so it doesn't log everything as 127.0.0.1.
      add-subnet = "32,128";
    };
  };

  # Prevent dhcpcd from overwriting resolved's stub with DHCP-supplied servers.
  networking.dhcpcd.extraConfig = "nooption domain_name_servers";

  users = {
    defaultUserShell = pkgs.zsh;
    mutableUsers = false;
    groups.i2c = {};
    groups.gpio = {};

    users.ritiek = {
      isNormalUser = true;
      # Keep user systemd services (e.g. pipewire/wireplumber) running without
      # an interactive login. Required for headless Bluetooth audio at boot.
      linger = true;
      extraGroups = [
        "wheel"
        "i2c"
        "gpio"
        "adbusers"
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

    users.immi = {
      isNormalUser = true;
      extraGroups = [
        "wheel"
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

  # nixpkgs.config.permittedInsecurePackages = [
  #   "jitsi-meet-1.0.8043"
  # ];

  services = {
    fstrim = {
      enable = true;
      interval = "weekly";
    };

    udisks2.enable = true;

    udev.extraRules = ''
      KERNEL=="i2c-[0-9]*", GROUP="i2c", MODE="0660"
      SUBSYSTEM=="gpio", KERNEL=="gpiochip*", GROUP="gpio", MODE="0660"
    '';
    
    openssh = {
      enable = true;
      startWhenNeeded = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        X11Forwarding = true;
        X11UseLocalhost = false;
      };
      knownHosts = {
        "github.com".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
      };
    };

    pipewire = {
      enable = true;
      # Headless box: socket activation never triggers without an interactive
      # login, leaving pipewire dead and bluez without an A2DP backend.
      # Start pipewire/wireplumber at boot instead. See wantedBy + linger below.
      # https://wiki.nixos.org/wiki/PipeWire (Headless operation)
      socketActivation = false;
      alsa = {
        enable = true;
        support32Bit = true;
      };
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
              bluez5.roles = [ a2dp_sink a2dp_source bap_sink bap_source hsp_hs hsp_ag hfp_hf hfp_ag ]
              bluez5.codecs = [ sbc sbc_xq aac ]
              bluez5.auto-connect = [ a2dp_sink a2dp_source ]
            }
          '')
        ];
      };
      pulse.enable = true;
      jack.enable = true;

      # use the example session manager (no others are packaged yet so this is enabled by default,
      # no need to redefine it in your config for now)
    };

    # NOTE: This doesn't seem to work as is since Jitsi requires HTTPS.
    # jitsi-meet = {
    #   enable = true;
    #   hostName = "pilab.lion-zebra.ts.net";
    #   nginx.enable = false;
    #   config = {
    #     enableInsecureRoomNameWarning = true;
    #     fileRecordingsEnabled = false;
    #     liveStreamingEnabled = false;
    #     prejoinPageEnabled = true;
    #   };
    #   interfaceConfig = {
    #     SHOW_JITSI_WATERMARK = false;
    #     SHOW_WATERMARK_FOR_GUESTS = false;
    #   };
    # };
    #
    # jitsi-videobridge.openFirewall = true;

    syncplay = {
      enable = true;
      passwordFile = config.sops.secrets."syncplay.password".path;
    };
  };

  # With socket activation disabled, start wireplumber at boot so the bluez
  # A2DP backend is registered before any device tries to connect (headless).
  # https://wiki.nixos.org/wiki/PipeWire (Headless operation)
  systemd.user.services.wireplumber.wantedBy = [ "default.target" ];

  programs = {
    nix-index-database.comma.enable = true;
    zsh.enable = true;
    # gnupg.agent.enable = true;
    # opencode's /terminal runs a prebuilt glibc opencode-pty binary.
    nix-ld.enable = true;
  };

  virtualisation = {
    oci-containers.backend = "docker";
    docker = {
      enable = true;
      autoPrune.enable = true;
      # Expand docker's pool of available subnets by creating
      # smaller subnets.
      # At the time of writing this - docker defaults this to
      # 32, which means it can allocate subnets to a maximum
      # of 32 docker compose swarms at the same time.
      daemon.settings = {
        bip = "10.255.0.1/24";
        fixed-cidr = "10.255.0.0/24";
        default-address-pools = [
          { base = "10.240.0.0/12"; size = 24; }    # ~4096 /24 networks
          { base = "172.20.0.0/16"; size = 24; }    # +256 /24 networks
        ];
        mtu = 9000;
      };
    };
  };

  security = {
    sudo.enable = false;
    sudo-rs = {
      enable = true;
      wheelNeedsPassword = lib.mkDefault false;
    };
  };

  # This are needed when forwarding X11 over SSH or otherwise if I setup a
  # desktop environment in the future.
  fonts = {
    fontDir.enable = true;
    packages = with pkgs; [
      cantarell-fonts
      material-design-icons
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif

      nerd-fonts.fantasque-sans-mono
      nerd-fonts.inconsolata-go
      nerd-fonts.jetbrains-mono
      # nerd-fonts.fira-code
      # nerd-fonts.noto
    ];
  };

  # NOTE: For modes supported by the CPU, run:
  # $ cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_governors
  powerManagement.cpuFreqGovernor = "schedutil";

  zramSwap = {
    enable = true;
    memoryPercent = 250;
  };

  # zram-generator has no knob for zram's algorithm_params, and the kernel only
  # reads it before disksize is written -- writes after init return 0 but do
  # nothing. Hook the template unit (NixOS gives it util-linux on PATH for
  # mkswap; a per-instance override loses that and swap fails to come up) so
  # ExecStartPre lands after dev-zram0.device and before zram-generator
  # initialises the device.
  #
  # zram compresses each 16K page on its own, so levels must be compared on
  # single pages. On 800 real swapped pages from this box (ratio, compress
  # speed; decompress is the same for every zstd level):
  #   lz4 2.70x 497MB/s | zstd1 3.76x 216MB/s | zstd3 3.82x 162MB/s | zstd6 3.96x 55MB/s
  # Level 6 spent 45% of all CPU compressing; level 1 needs ~5% more RAM for a
  # quarter of that. Dictionaries and higher levels gained 4% at most.
  systemd.services."systemd-zram-setup@".serviceConfig.ExecStartPre =
    "${pkgs.runtimeShell} -c 'echo algo=zstd level=1 > /sys/block/zram0/algorithm_params'";

  # zram refaults are a zstd decompress from RAM; file-cache refaults are an
  # NVMe read behind LUKS. Reclaim was still evicting file pages over anon
  # (pgsteal_file 1.2T pages vs pgsteal_anon 338M in 24h) and the zram device
  # sat 40% empty, so bias reclaim towards anon: 180 lets the unused zram
  # capacity absorb cold pages instead of re-reading container libs off disk.
  # Same tuning as radrubble/chocomelt; page-cluster 0 swaps one page at a
  # time, which is what zram wants.
  boot.kernel.sysctl = {
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
    # khugepaged raises min_free_kbytes to 400MB here (16K pages x 8 fake NUMA
    # nodes), leaving 500-600MB of RAM unused. The scale factor keeps enough
    # headroom for kswapd to stay ahead of direct reclaim.
    "vm.min_free_kbytes" = 65536;
    "vm.watermark_scale_factor" = 100;
    "vm.watermark_boost_factor" = 0;
  };

  # btrfs defaults to 4MB of readahead, which fills RAM with file pages nobody
  # asked for. The LUKS drives mount later: homelab-mount re-applies this.
  systemd.tmpfiles.settings."10-btrfs-readahead"."/sys/fs/btrfs/*/bdi/read_ahead_kb".w.argument = "128";

  # In RAM only: journald's mmap'd files wrote ~70GB a day to the NVMe.
  services.journald.settings.Journal = {
    Storage = "volatile";
    RuntimeMaxUse = "64M";
  };

  networking.localCommands = ''
    # Prioritize default route over Tailscale route for default gateway.
    ip rule del to 192.168.2.0/24 priority 2500 lookup main 2>/dev/null || true
    ip rule add to 192.168.2.0/24 priority 2500 lookup main
  '';

  boot.tmp = {
    useTmpfs = false;
    cleanOnBoot = true;
  };

  systemd.settings.Manager.RuntimeWatchdogSec = "360s";

  # nix.settings = {
  #   extra-platforms = [ "armv6l-linux" ];
  #   system-features = [ "benchmark" "big-parallel" "nixos-test" "gccarch-armv6kz" ];
  # };

  hardware.enableRedistributableFirmware = true;
  system.stateVersion = "24.11";
}
