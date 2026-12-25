# Feishin, tied to the Navidrome on pilab and logged in to it on first start.
{ config, pkgs, ... }:
let
  # Desktop Feishin ignores SERVER_LOCK and has no way to pass credentials or settings.
  feishin = pkgs.feishin.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./auto-login.patch ./declared-settings.patch ];
  });
  username = config.sops.secrets."navidrome.username".path;
  password = config.sops.secrets."navidrome.password".path;

  # What differs from Feishin's defaults. These win at every start, so changing one of them in
  # the app only lasts until it closes; everything else is still changed and saved in the app.
  # Named after Feishin's own stores: Settings > Advanced > Export shows the names of the first.
  # In a list, an attrset changes the items with those ids and a list replaces all of it.
  settings = {
    store_settings = {
      font.builtIn = "Poppins";
      general = {
        albumBackgroundBlur = 3;
        artistBackgroundBlur = 3;
        confirmQueueChanges = false;
        sidebarPlaylistFolders = true;
        homeItems = map (id: { inherit id; disabled = false; }) [
          "genres"
          "mostPlayed"
          "random"
          "recentlyAdded"
          "recentlyPlayed"
          "recentlyReleased"
          "playlists"
        ];
        # Shown under the title in the full-screen player.
        playerItems = map (id: { inherit id; disabled = !(builtins.elem id [ "codec" "release_year" ]); }) [
          "album"
          "artist"
          "title"
          "bit_depth"
          "bit_rate"
          "bpm"
          "codec"
          "date"
          "disc_number"
          "genres"
          "release_date"
          "release_type"
          "release_year"
          "sample_rate"
          "track_number"
          "year"
        ];
      };
      lists = {
        fullScreen.table = {
          enableHeader = true;
          columns = releaseYear // { rowIndex.isEnabled = true; };
        };
        playlistSong.table.columns = releaseYear;
        queueSong.table.columns = releaseYear;
        song.table.columns = releaseYear;
      };
      lyrics = {
        alignment = "center";
        showMatch = true;
        showProvider = true;
      };
      visualizer.audiomotionanalyzer.maxDecibels = -25;
      window = {
        tray = false;
        windowBarStyle = "linux"; # the window manager's frame, not Feishin's own title bar
      };
    };
    store_full_screen_player = {
      dynamicImageBlur = 1.5;
      opacity = 60;
    };
    # The large album art at the bottom of the sidebar.
    store_app.sidebar.image = true;
  };
  releaseYear = {
    year.isEnabled = false;
    releaseYear.isEnabled = true;
  };
  settingsFile = pkgs.writeText "feishin-settings.json" (builtins.toJSON settings);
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
          --run 'export FEISHIN_SETTINGS="$(cat ${settingsFile})"' \
          --run 'export SERVER_USERNAME="$(cat ${username})" SERVER_PASSWORD="$(cat ${password})"'
      '';
    })
  ];
}
