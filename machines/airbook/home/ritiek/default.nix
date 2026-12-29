{ pkgs, inputs, config, lib, ... }:
{
  # Shared with the opencode photocraft MCP bridge (see modules/home/opencode).
  sops.secrets."photocraft.token" = {};
  # PS4 Remote Play registration, see mishy.
  sops.secrets."chiaki/Chiaki.conf" = {};
  # OpenCode MCP credentials copied from the Mac backup.
  sops.secrets."slack_mcp.client_secret" = {};
  sops.secrets."posthog_mcp.authorization" = {};
  sops.secrets."phoenix_mcp.api_key" = {};
  sops.secrets."phoenix_mcp.client_headers" = {};
  sops.secrets."phoenix_mcp.url" = {};
  sops.secrets."metabase_mcp.url" = {};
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
    # The standalone docker-compose only finds buildx here. Without it, it uses the classic
    # builder, whose cache `docker image prune` deletes.
    file.".docker/cli-plugins/docker-buildx".source =
      "${pkgs.docker-buildx}/libexec/docker/cli-plugins/docker-buildx";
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
      (import ../../../../modules/solidcraft.nix { inherit pkgs; })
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
      just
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
      # With our wrapped opencode, which exports the API keys.
      (inputs.openchamber.packages.${pkgs.stdenv.hostPlatform.system}.openchamber-desktop.override {
        opencodeCli = config.programs.opencode.package;
      })
      sqlcipher
      sqldiff

      python3
      python3Packages.pip
      python3Packages.ipython
      python3Packages.bk7231tools

      pavucontrol

      gh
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
    ssh.includes = [ "~/.ssh/config.d/private-ips" ];

    # MCP servers from the Mac backup. Remote names and URLs match its saved
    # OAuth logins; those are imported into OpenCode's credential table.
    opencode.settings.mcp.servers = {
      slack = {
        type = "remote";
        url = "https://mcp.slack.com/mcp";
        oauth = {
          client_id = "4920049546597.12384462503109";
          client_secret = "{file:${config.sops.secrets."slack_mcp.client_secret".path}}";
          scope = "search:read.public search:read.private search:read.mpim search:read.im search:read.files search:read.users files:read chat:write channels:history groups:history mpim:history im:history channels:read groups:read im:read mpim:read users:read users:read.email reactions:read reactions:write canvases:read canvases:write";
          redirect_uri = "http://127.0.0.1:19876/mcp/oauth/callback";
        };
      };
      signoz = {
        type = "remote";
        url = "https://mcp.us.signoz.cloud/mcp";
      };
      posthog = {
        type = "remote";
        url = "https://mcp.posthog.com/mcp";
      };
      posthog-local = {
        type = "remote";
        url = "https://mcp.posthog.com/mcp";
        oauth = false;
        headers.Authorization = "{file:${config.sops.secrets."posthog_mcp.authorization".path}}";
      };
      sentry = {
        type = "remote";
        url = "https://mcp.sentry.dev/mcp";
      };
      jira = {
        type = "remote";
        url = "https://mcp.atlassian.com/v1/mcp";
      };
      notion = {
        type = "remote";
        url = "https://mcp.notion.com/mcp";
      };
      metabase = {
        type = "remote";
        url = "{file:${config.sops.secrets."metabase_mcp.url".path}}";
      };
      # Drives the open SolidCraft window if it allows agents, else runs without one.
      solidcraft = {
        type = "local";
        command = [
          "${import ../../../../modules/solidcraft.nix { inherit pkgs; }}/bin/solidcraft-cli"
          "mcp"
          "--allow-path"
          "${config.home.homeDirectory}/Downloads"
        ];
      };
      phoenix = {
        type = "local";
        command = [
          "${pkgs.nodejs_24}/bin/node"
          "${pkgs.nodejs_24}/bin/npx"
          "-y"
          "@arizeai/phoenix-mcp@4.3.13"
          "--baseUrl"
          "{file:${config.sops.secrets."phoenix_mcp.url".path}}"
          "--apiKey"
          "{file:${config.sops.secrets."phoenix_mcp.api_key".path}}"
        ];
        environment = {
          PATH = lib.makeBinPath [ pkgs.nodejs_24 pkgs.bash ];
          PHOENIX_CLIENT_HEADERS = "{file:${config.sops.secrets."phoenix_mcp.client_headers".path}}";
        };
      };
      google-sheets = {
        type = "local";
        command = [
          "${pkgs.uv}/bin/uvx"
          "--with"
          "mcp<2"
          "mcp-google-sheets"
        ];
        environment = {
          PATH = lib.makeBinPath [ pkgs.uv pkgs.git pkgs.coreutils pkgs.python3 ];
          UV_PYTHON = "${pkgs.python3}/bin/python3";
          UV_PYTHON_DOWNLOADS = "never";
          CREDENTIALS_PATH = "${config.home.homeDirectory}/.config/opencode/mcp-google-sheets/credentials.json";
          TOKEN_PATH = "${config.home.homeDirectory}/.config/opencode/mcp-google-sheets/token.json";
        };
      };
    };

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
      # Not enableSessionWide, see mishy. Run a game with `mangohud <game>` for the overlay.
      enable = true;
      settings = {
        full = true;
        cpu_load_change = true;
        # Turn off display by default. Use Rshift + F12 to toggle.
        no_display = true;
      };
    };
  };

  # Open links in Chromium. modules/home/zsh sets BROWSER to Zen for all machines.
  programs.zsh.envExtra = lib.mkAfter ''
    export BROWSER="chromium"
  '';
  xdg.mimeApps = {
    enable = true;
    defaultApplications = lib.genAttrs [
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "text/html"
      "application/xhtml+xml"
    ] (_: [ "chromium-browser.desktop" ]);
  };
}
