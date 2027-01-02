# Upstream's prebuilt aarch64 release. nixpkgs has solidcraft too, but aarch64 is not in the
# binary cache and compiling it ran airbook out of memory.
{ pkgs }:
pkgs.stdenv.mkDerivation rec {
  pname = "solidcraft";
  version = "0.80.0";
  src = pkgs.fetchurl {
    url = "https://github.com/tangency-labs/solidcraft/releases/download/v${version}/solidcraft-${version}-linux-aarch64.tar.gz";
    hash = "sha256-lRHqLyr9hoWPJxIwJnXxP7TVn0Xi67yGGHqVWa6Fnw0=";
  };
  nativeBuildInputs = [ pkgs.autoPatchelfHook ];
  buildInputs = [ pkgs.stdenv.cc.cc.lib ];
  # Opened at run time, so autoPatchelf cannot see them (same list as nixpkgs).
  runtimeDependencies = with pkgs; [
    wayland libxkbcommon libglvnd vulkan-loader dbus.lib
    libx11 libxcursor libxi libxrandr libxrender libxext libxcb
  ];
  dontStrip = true;
  installPhase = ''
    mkdir $out
    cp -r bin share $out/
  '';
  meta.mainProgram = "solidcraft";
}
