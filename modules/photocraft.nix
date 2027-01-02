# The artcraft flake only packages the x86_64 AppImage, but upstream releases an aarch64 one too.
{ pkgs, inputs }:
let
  inherit (pkgs.stdenv.hostPlatform) system isAarch64;
in
if isAarch64 then
  (import inputs.artcraft { inherit pkgs; }).photocraft.overrideAttrs (old: rec {
    version = "0.25.0";
    src = pkgs.appimageTools.extract {
      inherit (old) pname;
      inherit version;
      src = pkgs.fetchurl {
        url = "https://github.com/storytold/photocraft/releases/download/v${version}/photocraft-${version}-linux-aarch64.AppImage";
        hash = "sha256-CE9yKX9bXepfVWQvBkBkLuygQvdqfjNBwgDbm4a15tw=";
      };
    };
    # New since the flake's 0.23.1: opened at run time to find the installed fonts.
    runtimeDependencies = old.runtimeDependencies ++ [ pkgs.fontconfig.lib ];
    meta = old.meta // { platforms = [ system ]; };
  })
else
  inputs.artcraft.packages.${system}.photocraft
