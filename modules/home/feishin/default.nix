# Feishin, tied to the Navidrome on pilab and logged in to it on first start.
{ config, pkgs, ... }:
let
  # Desktop Feishin ignores SERVER_LOCK and has no way to pass credentials.
  feishin = pkgs.feishin.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./auto-login.patch ];
  });
  username = config.sops.secrets."navidrome.username".path;
  password = config.sops.secrets."navidrome.password".path;
in
{
  # Its own file, so every machine importing this module shares one copy (see .sops.yaml).
  sops.secrets."navidrome.username".sopsFile = ./secrets.yaml;
  sops.secrets."navidrome.password".sopsFile = ./secrets.yaml;

  home.packages = [
    (pkgs.symlinkJoin {
      name = "feishin";
      paths = [ feishin ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/feishin \
          --set SERVER_NAME Navidrome \
          --set SERVER_TYPE navidrome \
          --set SERVER_URL http://pilab.lion-zebra.ts.net:4533 \
          --set SERVER_LOCK true \
          --run 'export SERVER_USERNAME="$(cat ${username})" SERVER_PASSWORD="$(cat ${password})"'
      '';
    })
  ];
}
