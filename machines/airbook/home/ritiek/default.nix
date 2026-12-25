{ lib, pkgs, inputs, config, ... }:
{
  # Shared with the opencode photocraft MCP bridge (see modules/home/opencode).
  sops.secrets."photocraft.token" = {};
  # PS4 Remote Play registration, see mishy.
  sops.secrets."chiaki/Chiaki.conf" = {};
  home.sessionVariables = {
    PHOTOCRAFT_CONTROL_PORT = "9812";
    PHOTOCRAFT_CONTROL_TOKEN_FILE = config.sops.secrets."photocraft.token".path;
  };

  imports = [
    inputs.sops-nix.homeManagerModule
    ./opentabletdriver.nix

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
    ./../../../../modules/home/mpv.nix
    ./../../../../modules/home/jellyfin-mpv-shim.nix
    ./../../../../modules/home/zen-browser.nix
    ./../../../../modules/home/glava
    ./../../../../modules/home/feishin
    ./../../../../modules/home/sioyek.nix
    ./../../../../modules/home/opencode
    ./../../../../modules/home/direnv.nix
    ./../../../../modules/home/rbw.nix
  ];

  # Require the post-quantum host key: only preferring it would let a forged Ed25519 one through.
  # Add the offline machines once they have theirs.
  programs.ssh.settings.${lib.concatStringsSep " " ((map (host: "${host}.lion-zebra.ts.net") [
    "alcove"
    "chocomelt"
    "clawsiecats"
    "keyberry"
    "mishy"
    "pilab"
    "radrubble"
  ]) ++ [ "192.168.3.1" ])}.HostKeyAlgorithms = "ssh-mldsa44-ed25519";

  nixpkgs.config.allowUnfree = true;

  nixpkgs.overlays = [
    inputs.nur.overlays.default
    inputs.nixpkgs-wayland.overlay
    # Apple's display driver has no gamma table, only a colour matrix, so night light needs
    # niri c7616326 and its three parent commits. Drop once nixpkgs has a niri newer than 26.04.
    (_final: prev: {
      niri = prev.niri.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../../niri-ctm-night-light.patch ];
      });
    })
    (final: _prev: {
      unstable = import inputs.unstable {
        inherit (final) system;
        config.allowUnfree = true;
      };
    })
  ];

  nixpkgs.config.permittedInsecurePackages = [
    "qtwebengine-5.15.19"
  ];

  home = {
    stateVersion = "26.11";
    username = "ritiek";
    homeDirectory = "/home/ritiek";
    # mishy's list, minus what doesn't exist for aarch64-linux: spotify,
    # android-studio (and lutris and steam from its other modules).
    packages = with pkgs; [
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
      iotop
      sd
      compsize
      playerctl
      nwg-look
      libsForQt5.qt5ct

      nemo
      calibre

      unstable.krita
      unstable.blender
      gimp3
      (import ../../../../modules/photocraft.nix { inherit pkgs inputs; })

      wl-clipboard-rs
      wev
      any-nix-shell
      android-tools
      unstable.libreoffice-fresh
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
      yubioath-flutter
      chafa

      element-desktop
      simplex-chat-desktop
      (import ../../../../modules/slack.nix { inherit pkgs; })
      # Without its .md file association.
      (inputs.notion-desktop.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
        postInstall = ''
          substituteInPlace $out/share/applications/*.desktop \
            --replace-fail "text/markdown;text/x-r-markdown;" ""
        '';
      })
      sqlcipher
      sqldiff

      python3
      python3Packages.pip
      python3Packages.ipython
      python3Packages.bk7231tools

      pavucontrol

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

      kooha
      iperf

      nix-tree

      deploy-rs
      inputs.sops-shell.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };

  programs = {
    home-manager.enable = true;
    command-not-found.enable = true;
    jq.enable = true;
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

  xdg.mimeApps.enable = true;
}
