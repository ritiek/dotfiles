{ pkgs, inputs, ... }:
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
    ./../../../../modules/home/zen-browser.nix
    ./../../../../modules/home/opencode
    ./../../../../modules/home/direnv.nix
    ./../../../../modules/home/rbw.nix
  ];

  nixpkgs.config.allowUnfree = true;

  nixpkgs.overlays = [
    inputs.nur.overlays.default
    inputs.nixpkgs-wayland.overlay
  ];

  home = {
    stateVersion = "26.11";
    username = "ritiek";
    homeDirectory = "/home/ritiek";
    packages = with pkgs; [
      nix-output-monitor
      file
      unzip
      playerctl
      pavucontrol
      nemo
      wl-clipboard-rs
      any-nix-shell
    ];
  };

  programs = {
    home-manager.enable = true;
    command-not-found.enable = true;
    jq.enable = true;
    ripgrep.enable = true;
    fd.enable = true;
  };

  xdg.mimeApps.enable = true;
}
