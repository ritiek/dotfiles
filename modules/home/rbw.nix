{ pkgs, ... }:
{
  programs.rbw = {
    enable = true;
    settings = {
      email = "ritiekmalhotra123@gmail.com";
      # base_url = "https://vaultwarden.clawsiecats.omg.lol";
      base_url = "http://pilab.lion-zebra.ts.net:9446";
      lock_timeout = 300;
      # pinentry = pkgs.pinentry-qt;
      pinentry = pkgs.pinentry-gnome3;
    };
  };
}
