{ config, ... }:
{
  sops.secrets."github.token" = {};

  sops.templates."nix.conf" = {
    content = ''
      access-tokens = github.com=${config.sops.placeholder."github.token"}
    '';
    path = ".config/nix/nix.conf";
  };

  nix.gc = {
    automatic = true;
    dates = "daily";
    options = "--delete-old";
    persistent = true;
  };
}
