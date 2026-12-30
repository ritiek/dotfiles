{ pkgs, inputs, config, ... }:
{
  imports = [
    inputs.sops-nix.homeManagerModule

    ./../../../../modules/home/sops.nix
    ./../../../../modules/home/nix.nix
    ./../../../../modules/home/niri
    ./../../../../modules/home/theme.nix
    ./../../../../modules/home/ghostty.nix
    ./../../../../modules/home/zsh
    ./../../../../modules/home/git
    ./../../../../modules/home/neovim
    ./../../../../modules/home/shpool.nix
    ./../../../../modules/home/btop.nix
    ./../../../../modules/home/ssh.nix
    ./../../../../modules/home/rofi.nix
    ./../../../../modules/home/waybar
    ./../../../../modules/home/swaync
    ./../../../../modules/home/zen-browser.nix
    ./../../../../modules/home/glava
    ./../../../../modules/home/feishin
    ./../../../../modules/home/opencode
    ./../../../../modules/home/openchamber/server.nix
    ./../../../../modules/home/direnv.nix
    ./../../../../modules/home/rbw.nix
  ];

  nixpkgs.config.allowUnfree = true;

  nixpkgs.overlays = [
    inputs.nur.overlays.default
    inputs.nixpkgs-wayland.overlay

    # Bun baseline overlay for CPUs without AVX2
    (final: prev: {
      bun = prev.bun.overrideAttrs (oldAttrs: {
        src = prev.fetchurl {
          url = "https://github.com/oven-sh/bun/releases/download/bun-v${oldAttrs.version}/bun-linux-x64-baseline.zip";
          hash = "sha256-nYokKSpwaAkCBdqsCloiP19pc29Sh+N7+I07QDHtx1A=";
        };
      });

      # Rebuild opencode with baseline bun to avoid AVX2 illegal instruction errors
      opencode = prev.opencode.overrideAttrs (oldAttrs: {
        # Replace bun in nativeBuildInputs with our baseline version
        nativeBuildInputs = prev.lib.lists.map (drv:
          if prev.lib.hasInfix "bun" (drv.name or "")
          then final.bun
          else drv
        ) oldAttrs.nativeBuildInputs;
        # Add an environment variable to force different derivation hash
        BUN_BASELINE = "1";
      });
    })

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
  ];

  # nixpkgs.config.permittedInsecurePackages = [
  #   "qtwebengine-5.15.19"
  # ];

  home = {
    /* The home.stateVersion option does not have a default and must be set */
    stateVersion = "25.05";
    username = "ritiek";
    homeDirectory = "/home/ritiek";
    packages = with pkgs; [
      psmisc
      moreutils
      file
      nix-output-monitor

      unixtools.route
      unixtools.xxd
      zip
      unzip
      unrar-wrapper
      tree
      gdb
      iotop
      sd
      gdu
      playerctl
      nwg-look
      (unstable.lutris.override {
        extraPkgs = pkgs: [
          # # Bombsquad Game
          # python312
          # SDL2
          # libvorbis
          # libGL
          # openal
          # stdenv.cc.cc
        ];
        extraLibraries = pkgs: [
          # python312Packages.tkinter
        ];
      })

      wl-clipboard-rs
      wev
      any-nix-shell
      docker-compose
      cryptsetup
      openssl
      miniserve
      pavucontrol
      nmap
      dig
      iperf
      nix-tree
      deploy-rs
      lxqt.lxqt-policykit
      nemo
      ffmpeg
      # nur.repos.nltch.spotify-adblock
      inputs.sops-shell.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };

  programs = {
    home-manager.enable = true;
    command-not-found.enable = true;
    jq = {
      enable = true;
      # colors = {
      # };
    };
    ripgrep.enable = true;
    fd.enable = true;
    poetry.enable = true;
    imv.enable = true;

    mangohud = {
      enable = true;
      enableSessionWide = true;
      settings = {
        full = true;
        cpu_load_change = true;
        # Turn off display by default. Use Rshift + F12 to toggle.
        no_display = true;
      };
    };
  };

  services = {
    # playerctld.enable = true;
  };

  xdg.mimeApps.enable = true;

  # Auto-start niri on TTY1 login (no display manager, like mishy)
  programs.zsh.profileExtra = ''
    if [ "$(tty)" = "/dev/tty1" ] && [ -z "$(pidof niri)" ]; then
      export XDG_SESSION_TYPE=wayland
      exec niri --session
    fi
  '';
}
