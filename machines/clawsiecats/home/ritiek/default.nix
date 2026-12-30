{ pkgs, inputs, config, ... }:
{
  imports = [
    inputs.sops-nix.homeManagerModule

    ./../../../../modules/home/sops.nix
    ./../../../../modules/home/nix.nix
    ./../../../../modules/home/zsh
    ./../../../../modules/home/git
    ./../../../../modules/home/neovim
    # ./../../../../modules/home/zellij.nix
    ./../../../../modules/home/shpool.nix
    ./../../../../modules/home/btop.nix
    ./../../../../modules/home/ssh.nix
    ./../../../../modules/home/opencode
    ./../../../../modules/home/openchamber/server.nix
    ./../../../../modules/home/direnv.nix
  ];

  nixpkgs.overlays = [
    # Bun baseline overlay for CPUs without AVX2
    (final: prev: {
      bun = prev.bun.overrideAttrs (oldAttrs: {
        src = prev.fetchurl {
          url = "https://github.com/oven-sh/bun/releases/download/bun-v${oldAttrs.version}/bun-linux-x64-baseline.zip";
          hash = "sha256-3LI6GKHC//EtV7zvaW27tC62f94p9DgW7LWVRZokxGM=";
        };
      });
    })
  ];

  home = {
    stateVersion = "24.05";
    username = "ritiek";
    homeDirectory = "/home/ritiek";
    persistence = {
      "/nix/persist/files" = {
        files = [
          ".zsh_history"
        ];
        directories = [
          ".ssh"
          ".config/openchamber"
          # "ballistica-personal-release"
          {
            directory = "ballistica-personal-release";
            # Symlinking as mounting sets nosuid which is not what I want.
            # method = "symlink";
          }
        ];
        # allowOther = false;
      };
      "/nix/persist/cache" = {
        directories = [
          ".local/share/nvim"
          ".local/share/atuin"
          ".claude"

          ".opencode"
          ".config/opencode"
          ".local/share/opencode"
          ".cache/opencode"
        ];
        # allowOther = false;
      };
    };
    packages = with pkgs; [
      any-nix-shell
      psmisc
      moreutils
      file
      nix-output-monitor

      unzip
      unrar-wrapper
      sd
      gdu

      # docker-compose
      compose2nix

      iptables
      nmap
      dig
      cryptsetup
      openssl
      deploy-rs

      miniserve
      bore-cli
      iperf
    ];
  };
  programs = {
    command-not-found.enable = true;
    home-manager.enable = true;
    jq.enable = true;
    ripgrep.enable = true;
    fd.enable = true;
  };
}
