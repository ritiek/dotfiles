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
    ./../../../../modules/home/direnv.nix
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
