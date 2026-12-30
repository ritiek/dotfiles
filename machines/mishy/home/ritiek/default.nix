{ pkgs, inputs, config, ... }:
{
  # Shared with the opencode photocraft MCP bridge (see modules/home/opencode).
  sops.secrets."photocraft.token" = {};
  # PS4 Remote Play registration ([registered_hosts] + [manual_hosts]) for
  # Chiaki's default profile, merged into the live config on each launch.
  sops.secrets."chiaki/Chiaki.conf" = {};
  home.sessionVariables = {
    PHOTOCRAFT_CONTROL_PORT = "9812";
    PHOTOCRAFT_CONTROL_TOKEN_FILE = config.sops.secrets."photocraft.token".path;
  };

  imports = [
    inputs.sops-nix.homeManagerModule

    ./../../../../modules/home/sops.nix
    ./../../../../modules/home/nix.nix
    ./../../../../modules/home/gnupg.nix
    # ./../../../../modules/home/hyprland
    ./../../../../modules/home/niri
    ./../../../../modules/home/theme.nix
    ./../../../../modules/home/ghostty.nix
    # ./../../../../modules/home/wezterm
    ./../../../../modules/home/zsh
    ./../../../../modules/home/git
    ./../../../../modules/home/neovim
    # ./../../../../modules/home/zellij.nix
    ./../../../../modules/home/shpool.nix
    ./../../../../modules/home/btop.nix
    ./../../../../modules/home/ssh.nix
    ./../../../../modules/home/rofi.nix
    # Replaced by Noctalia (see modules/home/niri).
    # ./../../../../modules/home/waybar
    # ./../../../../modules/home/swaync
    ./../../../../modules/home/mpv.nix
    ./../../../../modules/home/jellyfin-mpv-shim.nix
    # ./../../../../modules/home/firefox.nix
    # ./../../../../modules/home/librewolf.nix
    ./../../../../modules/home/zen-browser.nix
    # ./../../../../moduleshome/nixconf/syncthing.nix
    ./../../../../modules/home/glava
    ./../../../../modules/home/feishin
    ./../../../../modules/home/sioyek.nix
    ./../../../../modules/home/opencode
    ./../../../../modules/home/openchamber/server.nix
    # ./../../../../modules/home/pi.nix
    ./../../../../modules/home/direnv.nix
    ./../../../../modules/home/rbw.nix
    ./../../../../modules/home/lutris.nix
    ./../../../../scripts/home/spotify-adblock-pinned.nix
  ];

  # TODO: Make adjustments and set this to false.
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.segger-jlink.acceptLicense = true;

  nixpkgs.overlays = [
    inputs.nur.overlays.default
    inputs.nixpkgs-wayland.overlay

    # (final: _prev: {
    #   local = import inputs.local {
    #     inherit (final) system;
    #     config.allowUnfree = true;
    #   };
    # })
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

  nixpkgs.config.permittedInsecurePackages = [
    "qtwebengine-5.15.19"
    "segger-jlink-qt4-874"
  ];

  home = {
    /* The home.stateVersion option does not have a default and must be set */
    stateVersion = "24.05";
    username = "ritiek";
    homeDirectory = "/home/ritiek";
    packages = with pkgs; [
      # spotify
      # local.piano-rs
      psmisc
      tigervnc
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
      # jq
      iotop
      # google-chrome
      sd
      playerctl
      nwg-look
      libsForQt5.qt5ct

      # # Can't join voice channels on dorion discord client and it
      # # seems to freeze randomly (wayland/gpu issues maybe)
      # dorion
      # # So having legcord (armcord) as a fallback for now
      # armcord
      # legcord
      # discord

      # osu-lazer-bin
      # XXX: Suffers from: https://github.com/efroemling/ballistica/discussions/697
      # bombsquad

      nemo
      calibre
      # protonvpn-gui
      # Replaced by Noctalia's polkit agent.
      # lxqt.lxqt-policykit

      unstable.krita
      unstable.blender
      gimp3
      inputs.artcraft.packages.${pkgs.stdenv.hostPlatform.system}.photocraft

      wl-clipboard-rs
      wev
      any-nix-shell
      android-tools
      android-studio
      unstable.libreoffice-fresh
      # wasistlos
      # thunderbird-bin
      # Looks like this available only for darwin:
      # libreoffice-bin
      transmission_4-gtk
      syncplay
      # chiaki-ng's QML UI fails to load with QT_STYLE_OVERRIDE=kvantum
      # ("module kvantum is not installed"), so unset it for chiaki.
      # Chiaki rewrites its config at runtime, so the sops credentials are
      # merged in (keeping local UI settings) instead of symlinked read-only.
      (symlinkJoin {
        name = "chiaki-ng";
        # shortcut: nanopb_generator.py became a bash wrapper (nixpkgs#598646) that
        # chiaki runs with python; point it at the real script. Drop once
        # nixpkgs#599542 lands.
        paths = [ (chiaki-ng.overrideAttrs (o: {
          cmakeFlags = o.cmakeFlags ++ [
            "-DNANOPB_GENERATOR_PY=${nanopb.generator}/bin/.nanopb_generator.py-wrapped"
          ];
        })) ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/chiaki --unset QT_STYLE_OVERRIDE \
            --run 'mkdir -p "$HOME/.config/Chiaki"' \
            --run '${crudini}/bin/crudini --ini-options=nospace --merge "$HOME/.config/Chiaki/Chiaki.conf" < ${config.sops.secrets."chiaki/Chiaki.conf".path}'
        '';
      })
      moonlight-qt
      scrcpy
      qtscrcpy

      # woeusb-ng
      wifite2
      mitmproxy
      docker-compose
      cryptsetup
      openssl
      ffmpeg
      gdu

      miniserve
      bore-cli

      yubikey-manager
      yubikey-personalization
      rage
      age-plugin-yubikey

      totp-cli
      # FIXME: Can't seem to install both these together.
      yubioath-flutter
      # fluffychat
      chafa

      element-desktop
      simplex-chat-desktop
      sqlcipher
      sqldiff

      python3
      python3Packages.pip
      python3Packages.ipython
      python3Packages.bk7231tools

      # rustc
      # cargo
      # rustfmt
      # clippy
      # go

      # gcc
      # gnumake
      # cmake
      # texlive.combined.scheme-full
      pavucontrol
      # dbeaver-bin
      # sqlitebrowser

      slack
      # telegram-desktop
      awscli2
      ssm-session-manager-plugin
      nmap
      dig
      fastgron
      nap
      imagemagick
      qrencode

      spotdl

      esptool
      tio
      python3Packages.tinytuya

      # nrfutil
      # nrf5-sdk
      # nrf-udev
      # nrfconnect
      # nrf-command-line-tools
      # nrfconnect-bluetooth-low-energy
      # python314Packages.west

      # wl-gammarelay-rs
      # wayvnc
      # wlvncc
      kooha
      iperf

      nix-tree

      deploy-rs
      inputs.sops-shell.packages.${pkgs.stdenv.hostPlatform.system}.default
      # inputs.rose-pine-hyprcursor.packages.${pkgs.stdenv.hostPlatform.system}.default

      # Repo got removed from NUR: https://github.com/nix-community/NUR/pull/707
      # Also broken: fetches mutable refs/heads/main with a fixed hash, so it
      # breaks whenever upstream pushes
      # (https://github.com/NL-TCH/nur-packages/issues/33).
      # Using pinned scripts/home/spotify-adblock-pinned.nix (imported above) instead.
      # nur.repos.nltch.spotify-adblock
      # ritiek.spotify-adblock

      # nur.repos.kira-bruneau.habitica
      # inputs.ghostty.packages."${pkgs.stdenv.hostPlatform.system}".default

      # local.BK7231GUIFlashTool

      # (pkgs.writeScriptBin "openwork" ''
      #   #!${pkgs.bash}/bin/bash
      #   exec "${inputs.rosa-flake-pkgs.packages.${pkgs.stdenv.hostPlatform.system}.openwork}/bin/OpenWork-Dev" "$@"
      # '')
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
    timidity.enable = true;
    gradle.enable = true;

    thunderbird = {
      enable = true;
      profiles.ritiek = {
        isDefault = true;
      };
    };

    joplin-desktop = {
      enable = true;
    };

    freetube = {
      enable = true;
      settings = {
        allowDashAv1Formats = true;
        checkForUpdates = false;
        defaultQuality = "1080";
        baseTheme = "catppuccinMocha";
      };
    };

    mangohud = {
      # Not enableSessionWide: it attaches to every Vulkan app (browsers, hex) and polls
      # the GPU nonstop. Lutris and Steam enable it for their games.
      enable = true;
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
}
