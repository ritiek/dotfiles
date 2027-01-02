{ pkgs, ... }:

# Pinned replacement for nur.repos.nltch.spotify-adblock.
# The NUR package fetches `refs/heads/main` of abba23/spotify-adblock with a
# fixed hash, so it breaks every time upstream pushes a new commit
# (https://github.com/NL-TCH/nur-packages/issues/33). This pins an exact
# revision instead.
let
  spotify-adblock = pkgs.rustPlatform.buildRustPackage {
    pname = "spotify-adblock";
    version = "1.0.3-unstable-2026-08-14";
    src = pkgs.fetchFromGitHub {
      owner = "abba23";
      repo = "spotify-adblock";
      rev = "0f1873638f5dd0ccd62741a518bbe4ccc7670cf9";
      hash = "sha256-zQiEByj/OjOMgy3JSjk3RyPAX//yYt/2s84f5Ok1uTI=";
    };
    cargoHash = "sha256-IZ1KCEV2tljCsdmNGZ53nE4PCxcVuGLL5sk9UYWZWK0=";

    patchPhase = ''
      substituteInPlace src/config.rs \
        --replace-fail 'const GLOBAL_CONFIG_DIR: &str = "/etc";' \
                  "const GLOBAL_CONFIG_DIR: &str = \"$out/etc\";"
    '';

    buildPhase = ''
      make
    '';

    installPhase = ''
      mkdir -p $out/etc/spotify-adblock
      install -D --mode=644 config.toml $out/etc/spotify-adblock
      mkdir -p $out/lib
      install -D --mode=644 --strip target/release/libspotifyadblock.so $out/lib
    '';
  };

  spotify-adblocked = pkgs.spotify.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.zip pkgs.unzip ];
    postInstall =
      (old.postInstall or "")
      + ''
        ln -s ${spotify-adblock}/lib/libspotifyadblock.so $libdir
        sed -i "s:^Name=Spotify.*:Name=Spotify-adblock:" "$out/share/spotify/spotify.desktop"
        wrapProgram $out/bin/spotify \
          --set LD_PRELOAD "${spotify-adblock}/lib/libspotifyadblock.so"

        # Hide the ad banner's empty box below the main view, with a rule in the banner's own
        # stylesheet. The grep fails the build if Spotify changes the markup the rule matches.
        unzip $out/share/spotify/Apps/xpui.spa dwp-leaderboard-component.{js,css}
        grep -qE '"div",\{className:[^{}]*,children:\[\(0,\w+\.jsx\)\("div",\{"data-testid":"test-ref-div"' \
          dwp-leaderboard-component.js
        echo 'div:has(> [data-testid="test-ref-div"]){display:none}' >> dwp-leaderboard-component.css
        zip $out/share/spotify/Apps/xpui.spa dwp-leaderboard-component.css
      '';
  });

in
{
  _module.args.spotify-adblock-pkg = spotify-adblocked;

  home.packages = [ spotify-adblocked ];
}
