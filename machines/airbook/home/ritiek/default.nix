{ pkgs, inputs, ... }:
{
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
    ./../../../../modules/home/zen-browser.nix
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

  # Close what niri started when logging out. Otherwise tray and background programs
  # (tailscale systray, ntfy) outlive the session and the next login adds a second copy.
  xdg.configFile."systemd/user/app-niri-.scope.d/logout.conf".text = ''
    [Unit]
    PartOf=graphical-session.target
  '';

  xdg.mimeApps.enable = true;
}
