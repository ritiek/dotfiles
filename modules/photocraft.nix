# The artcraft flake only packages the x86_64 AppImage, but upstream releases an aarch64 one too.
{ pkgs, inputs }:
let
  inherit (pkgs.stdenv.hostPlatform) system isAarch64;
in
if isAarch64 then
  (import inputs.artcraft { inherit pkgs; }).photocraft_0_23_1.overrideAttrs (old: {
    src = pkgs.appimageTools.extract {
      inherit (old) pname version;
      src = pkgs.fetchurl {
        url = "https://github.com/storytold/photocraft/releases/download/v${old.version}/photocraft-${old.version}-linux-aarch64.AppImage";
        hash = "sha256-5D1N675mzw6idiYJfydWhIF2pVQKPeWSUshd08dpgkY=";
      };
    };
    meta = old.meta // { platforms = [ system ]; };
  })
else
  inputs.artcraft.packages.${system}.photocraft
