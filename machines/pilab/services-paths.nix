{ everythingElsePath, homelabMediaPath, ... }:

let
  # Skipped for every app below (from the syncthing ignores chocomelt used).
  # SQLite -wal/-shm are left out deliberately: copying a sidecar without its
  # parent .db mid-write is worse than not copying it.
  arrExclude = [ "*.db-shm" "*.db-wal" "logs" "logs.db" ];

  services = {
    # home-assistant (/var/lib/hass) and hermes (/var/lib/hermes) moved to
    # radrubble, out of lsyncd's reach. The last copies stay under
    # ${homelabMediaPath}/services/{hass,hermes}.

    # The *arr stack, jellyfin and qbittorrent run on chocomelt, but their
    # state lives on EVERYTHING_ELSE here (exported to chocomelt over NFS), so
    # lsyncd copies their configs onto HOMELAB_MEDIA, where restic picks them
    # up like everything else under services/.
    radarr = {
      configSource = "${everythingElsePath}/arr/configs/radarr";
      configBackup = "${homelabMediaPath}/services/arr/radarr";
      exclude = arrExclude;
    };
    sonarr = {
      configSource = "${everythingElsePath}/arr/configs/sonarr";
      configBackup = "${homelabMediaPath}/services/arr/sonarr";
      exclude = arrExclude;
    };
    bazarr = {
      configSource = "${everythingElsePath}/arr/configs/bazarr";
      configBackup = "${homelabMediaPath}/services/arr/bazarr";
      exclude = arrExclude ++ [
        "/log"
        "/restore"
        "/config/releases.txt"
        "/config/announcements.json"
      ];
    };
    prowlarr = {
      configSource = "${everythingElsePath}/arr/configs/prowlarr";
      configBackup = "${homelabMediaPath}/services/arr/prowlarr";
      # Indexer definitions, re-downloaded on start.
      exclude = arrExclude ++ [ "/Definitions" ];
    };
    jellyseerr = {
      configSource = "${everythingElsePath}/arr/configs/jellyseerr";
      configBackup = "${homelabMediaPath}/services/arr/jellyseerr";
      exclude = arrExclude ++ [ "/anime-list.xml" ];
    };
    jellyfin = {
      configSource = "${everythingElsePath}/arr/configs/jellyfin";
      configBackup = "${homelabMediaPath}/services/arr/jellyfin";
      # data/metadata is ~9G of scraped artwork Jellyfin re-fetches;
      # data/data/backups holds a one-off ~9G manual webui export.
      exclude = arrExclude ++ [
        "/log"
        "/data/metadata"
        "/data/transcodes"
        "/data/data/*.bak*"
        "/data/data/*.old"
        "/data/data/backups"
        "/jellyfin/transcodes"
        "/rffmpeg/rffmpeg.log"
        "/.aspnet"
      ];
    };
    qbittorrent = {
      configSource = "${everythingElsePath}/qbittorrent/config";
      configBackup = "${homelabMediaPath}/services/qbittorrent/config";
      exclude = [
        "*.db-shm"
        "*.db-wal"
        "/qBittorrent/logs"
        "/qBittorrent/cache"
        "/qBittorrent/data/logs"
        "/qBittorrent/data/GeoDB"
      ];
    };
  };
in
{
  _module.args.servicePaths = services;
}
