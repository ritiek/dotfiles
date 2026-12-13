{ config, lib, pkgs, utils, everythingElsePath, homelabMediaPath, ... }:

let
  # qBittorrent's systemd service runs with a minimal PATH (coreutils/findutils/
  # gnugrep/gnused/systemd only, no curl), so writeShellApplication's PATH
  # wrapping (via runtimeInputs) is required for the script's `curl` call to
  # actually be found when qBittorrent invokes it as an AutoRun program.
  #
  # The ntfy token is never embedded in the script text: it's substituted
  # here with the sops-nix runtime secret *path* (not the secret value
  # itself -- that's only decrypted on-disk on chocomelt at activation time,
  # long after this Nix expression is evaluated/built on alcove).
  qbNotifyScript = pkgs.writeShellApplication {
    name = "qbittorrent-notify";
    runtimeInputs = [ pkgs.curl ];
    text = builtins.replaceStrings
      [ "@NTFY_TOKEN_FILE@" ]
      [ config.sops.secrets."ntfy.qbittorrent_token".path ]
      (builtins.readFile ./qbittorrent-notify.sh);
  };

  jellyfin-ffmpeg = import ./rockchip-ffmpeg.nix pkgs;
  # Swap the ffmpeg paths in jellyfin's wrapper instead of rebuilding the
  # dotnet app via jellyfin.override. Both outputs: the wrapper also puts
  # ffmpeg's lib output on LD_LIBRARY_PATH, which would load the old libav*.
  jellyfin = pkgs.symlinkJoin {
    name = "jellyfin-rkmpp-${pkgs.jellyfin.version}";
    inherit (pkgs.jellyfin) version meta;
    paths = [ pkgs.jellyfin ];
    postBuild = ''
      rm $out/bin/jellyfin
      sed -e 's|${pkgs.jellyfin-ffmpeg.bin}|${jellyfin-ffmpeg.bin}|g' \
          -e 's|${pkgs.jellyfin-ffmpeg.lib}|${jellyfin-ffmpeg.lib}|g' \
          ${pkgs.jellyfin}/bin/jellyfin > $out/bin/jellyfin
      grep -q ${jellyfin-ffmpeg.lib} $out/bin/jellyfin
      chmod +x $out/bin/jellyfin
    '';
  };
in

# Migrated from pilab's docker/oci-containers *arr stack. The Radarr/Sonarr/
# Bazarr/Prowlarr/qBittorrent/Jellyfin/Jellyseerr/Frigate state (databases,
# configs, media, downloads) lives on pilab's LUKS-encrypted EVERYTHING_ELSE
# partition, which pilab exports here over NFS at the same path, so every
# path inside it is unchanged.
#
# The mediaserver timer below mounts it and starts the stack on its own, at
# boot and whenever pilab (re)exports it after homelab-mount unlocks it.

let
  arrConfigs = "${everythingElsePath}/arr/configs";
  qbtConfig = "${everythingElsePath}/qbittorrent/config";

  # Nixarr's per-service systemd unit names (seerr.service, not
  # jellyseerr.service; qui.service is a separate WebUI proxy unit alongside
  # qbittorrent.service). In start order.
  units = [
    "qbittorrent.service"
    "qui.service"
    "prowlarr.service"
    "radarr.service"
    "sonarr.service"
    "bazarr.service"
    "seerr.service"
    "jellyfin.service"
    "frigate.service" # ./frigate.nix
  ];
  unitList = lib.concatStringsSep " " units;
  mountUnit = "${utils.escapeSystemdPath everythingElsePath}.mount";

  requiredMounts = [ everythingElsePath ];
in
{
  # Decrypted from the default system sops file (machines/chocomelt/secrets.yaml).
  # Owned by qbittorrent since qbittorrent-notify.sh runs as that user (exec'd
  # directly by qBittorrent's AutoRun, not via a systemd EnvironmentFile).
  sops.secrets."ntfy.qbittorrent_token" = {
    owner = "qbittorrent";
  };
  # Full "@ByteArray(salt:hash)" value for qBittorrent's WebUI\Password_PBKDF2.
  sops.secrets."qbittorrent.password_pbkdf2" = {
    owner = "qbittorrent";
  };

  nixarr = {
    enable = true;
    stateDir = "${everythingElsePath}/.state/nixarr";

    radarr = {
      enable = true;
      stateDir = "${arrConfigs}/radarr";
      openFirewall = true;
    };
    sonarr = {
      enable = true;
      stateDir = "${arrConfigs}/sonarr";
      openFirewall = true;
    };
    bazarr = {
      enable = true;
      stateDir = "${arrConfigs}/bazarr";
    };
    prowlarr = {
      enable = true;
      stateDir = "${arrConfigs}/prowlarr";
      openFirewall = true;
    };
    qbittorrent = {
      enable = true;
      stateDir = qbtConfig;
      openFirewall = true;
      # nixarr always sets services.qbittorrent.serverConfig non-empty,
      # which triggers an ExecStartPre that copies a store-generated
      # qBittorrent.conf, wiping any WebUI password changes on restart.
      # Setting WebUI credentials here keeps them stable across reboots.
      extraConfig = {
        Application = {
          # Restores pilab's old file-logging behaviour, pointed at the new
          # nixarr stateDir instead of the old docker /config path.
          "FileLogger\\Enabled" = true;
          "FileLogger\\Path" = "${qbtConfig}/qBittorrent/logs";
          "FileLogger\\Backup" = true;
          "FileLogger\\DeleteOld" = true;
          "FileLogger\\MaxSizeBytes" = 66560;
          "FileLogger\\Age" = 1;
          "FileLogger\\AgeType" = 1;
        };
        LegalNotice.Accepted = true;
        Network = {
          "PortForwardingEnabled" = false;
          "Cookies" = "@Invalid()";
        };
        Core.AutoDeleteAddedTorrentFile = "Never";
        BitTorrent = {
          # Restores pilab's old behaviour: no ratio/seeding-time limits (the
          # *arr apps manage removal) and torrents write directly to their
          # final folder instead of using a `.incomplete` staging path.
          "Session\\GlobalMaxRatio" = 1;
          "Session\\GlobalMaxSeedingMinutes" = 1;
          "Session\\GlobalMaxInactiveSeedingMinutes" = 1;
          "Session\\UseAlternativeGlobalSpeedLimit" = false;
          "Session\\TempPathEnabled" = false;
          # Override nixarr's default (${nixarr.mediaDir}/qbittorrent) to point
          # at the EVERYTHING_ELSE drive where the migrated data lives.
          "Session\\DefaultSavePath" = "${everythingElsePath}/qbittorrent/downloads";
          "Session\\TempPath" = "${everythingElsePath}/qbittorrent/downloads/.incomplete";
        };
        Preferences = {
          "WebUI\\Username" = "ritiek";
          # Substituted from sops at service start, see ExecStartPre below.
          "WebUI\\Password_PBKDF2" = "@QBT_WEBUI_PASSWORD_PBKDF2@";
          "Connection\\UPnP" = false;
          "General\\Locale" = "en";
          "General\\StatusbarExternalIPDisplayed" = true;
          # Override nixarr's default download paths to use EVERYTHING_ELSE.
          "Downloads\\SavePath" = "${everythingElsePath}/qbittorrent/downloads";
          "Downloads\\TempPath" = "${everythingElsePath}/qbittorrent/downloads/.incomplete";
          "Downloads\\ScanDirsV2" = builtins.toJSON {
            "${everythingElsePath}/qbittorrent/downloads/.watch" = 0;
          };
        };
        AutoRun = {
          # qBittorrent re-saves its own preferences (including AutoRun) to
          # this file shortly after startup, and its serializer does not
          # round-trip quoted/multi-word Program arguments faithfully (it
          # drops the quotes and the spaces between placeholders). Keep the
          # title as a single unquoted token to avoid corrupting the args.
          "OnTorrentAdded\\Enabled" = true;
          "OnTorrentAdded\\Program" = "${qbNotifyScript}/bin/qbittorrent-notify Download_Added %N %L %G %F %D %C %Z %T %I";
          # qBittorrent's "run program on torrent finished" feature is a
          # legacy holdover with misleading naming: despite the symmetrical
          # OnTorrentAdded/* naming, it actually reads/writes the flat keys
          # AutoRun/enabled + AutoRun/program (lowercase, no "OnTorrentFinished"
          # segment at all) -- confirmed in qBittorrent's own source
          # (src/base/preferences.cpp: isAutoRunOnTorrentFinishedEnabled()
          # reads "AutoRun/enabled", getAutoRunOnTorrentFinishedProgram()
          # reads "AutoRun/program"). Setting "OnTorrentFinished\Enabled"/
          # "OnTorrentFinished\Program" here was a no-op: qBittorrent never
          # reads those keys, so the finished-notification silently never fired.
          "enabled" = true;
          "program" = "${qbNotifyScript}/bin/qbittorrent-notify Download_Finished %N %L %G %F %D %C %Z %T %I";
        };
        RSS.AutoDownloader = {
          "DownloadRepacks" = true;
          # Backslashes are doubled: qBittorrent's underlying QSettings INI
          # reader silently drops `\<letter>` sequences it doesn't recognize
          # as an escape (e.g. `\d`, `\-`), so a literal single backslash
          # needs to be written as `\\` to survive the round-trip.
          "SmartEpisodeFilter" = ''s(\\d+)e(\\d+), (\\d+)x(\\d+), "(\\d{4}[.\\-]\\d{1,2}[.\\-]\\d{1,2})", "(\\d{1,2}[.\\-]\\d{1,2}[.\\-]\\d{4})"'';
        };
      };
    };
    jellyfin = {
      enable = true;
      package = jellyfin;
    };
    seerr = {
      enable = true;
      stateDir = "${arrConfigs}/jellyseerr";
      openFirewall = true;
    };
  };

  # Nixarr forces a 4-subdir stateDir layout (log/cache/data/config) under
  # nixarr.jellyfin.stateDir. The migrated pilab data already has separate
  # {data,cache,log} subdirs but its XML configs sit at the TOP LEVEL of
  # arr/configs/jellyfin (no extra "config" nesting) -- point services.jellyfin
  # directly at the existing layout instead of nixarr's stateDir convention.
  services.jellyfin = {
    configDir = lib.mkForce "${arrConfigs}/jellyfin";
    dataDir = lib.mkForce "${arrConfigs}/jellyfin/data";
    cacheDir = lib.mkForce "${arrConfigs}/jellyfin/cache";
    logDir = lib.mkForce "${arrConfigs}/jellyfin/log";
    openFirewall = lib.mkForce true;
    hardwareAcceleration = {
      enable = true;
      type = "rkmpp";
      device = "/dev/mpp_service";
    };
    # The migrated encoding.xml is pilab's QSV config; own it declaratively.
    forceEncodingConfig = true;
    transcoding = {
      # RK3566 has no hardware HDR tonemapping; software is too slow here.
      enableToneMapping = false;
      throttleTranscoding = true;
      enableHardwareEncoding = true;
      hardwareEncodingCodecs.hevc = true;
      hardwareDecodingCodecs = {
        h264 = true;
        hevc = true;
        hevc10bit = true;
        mpeg2 = true;
        vp8 = true;
        vp9 = true;
      };
    };
  };

  users.users.jellyfin.extraGroups = [ "video" "render" ];

  # TubeArchivist's videos from pilab (machines/pilab/compose/tubearchivist),
  # for the TubeArchivist Jellyfin plugin. Point the Jellyfin library at
  # exactly this path, not a subfolder: Jellyfin skips an empty/unreachable
  # library root instead of pruning it, but prunes folders that go missing.
  # Automount keeps the mountpoint present and retries on access, which also
  # recovers after pilab remounts HOMELAB_MEDIA; soft is safe since it's ro.
  boot.supportedFilesystems = [ "nfs" ];
  fileSystems."/media/tubearchivist" = {
    device = "pilab.lion-zebra.ts.net:${homelabMediaPath}/services/tubearchivist/videos";
    fsType = "nfs";
    options = [
      "ro"
      "nfsvers=4.2"
      "soft"
      "noatime"
      "noauto"
      "_netdev"
      "x-systemd.automount"
      "x-systemd.idle-timeout=10min"
      "x-systemd.mount-timeout=10s"
    ];
  };

  # pilab only exports EVERYTHING_ELSE while homelab-mount has it unlocked, so
  # the mediaserver service below mounts it instead of boot. hard, never soft:
  # the stack's SQLite databases live here, and a soft timeout drops writes.
  # After tailscaled so shutdown unmounts it while pilab is still reachable,
  # instead of hanging until the unmount times out.
  fileSystems.${everythingElsePath} = {
    device = "pilab.lion-zebra.ts.net:${everythingElsePath}";
    fsType = "nfs";
    options = [
      "rw"
      "nfsvers=4.2"
      "hard"
      "noatime"
      "noauto"
      "_netdev"
      "x-systemd.mount-timeout=30s"
      "x-systemd.after=tailscaled.service"
    ];
  };


  # Self-healing ownership fixups for the migrated pilab data: nixarr's
  # hardcoded per-service UIDs (radarr=275, sonarr=274, bazarr=232,
  # prowlarr=293, qbittorrent=72, jellyfin=146, seerr=262, group media=169)
  # don't match pilab's docker UIDs (1000, or 4311 for jellyfin).
  # systemd-tmpfiles-setup.service only runs once at boot, before
  # EVERYTHING_ELSE is mounted, so the mediaserver service re-runs
  # `systemd-tmpfiles --create` after mounting to apply these every time.
  #
  # Uses the structured `systemd.tmpfiles.settings` form (typed
  # mode/user/group/argument fields) instead of positional rule strings.
  systemd.tmpfiles.settings."nixarr-radrubble" = {
    "${arrConfigs}/radarr".Z = { user = "radarr"; group = "media"; };
    "${arrConfigs}/sonarr".Z = { user = "sonarr"; group = "media"; };
    "${arrConfigs}/bazarr".Z = { user = "bazarr"; group = "media"; };
    "${arrConfigs}/prowlarr".Z = { user = "prowlarr"; group = "prowlarr"; };
    "${arrConfigs}/jellyseerr".Z = { user = "seerr"; group = "seerr"; };
    "${arrConfigs}/jellyfin".Z = { user = "jellyfin"; group = "media"; };
    "${qbtConfig}".Z = { user = "qbittorrent"; group = "media"; };

    # nixarr's *-api oneshots rewrite these key files in place (keeping the
    # old group), and the *-api GIDs are dynamically allocated, so they
    # changed when the SD card was reflashed. Re-group them on every mount.
    "${config.nixarr.stateDir}/secrets/radarr.api-key".z = { group = "radarr-api"; };
    "${config.nixarr.stateDir}/secrets/sonarr.api-key".z = { group = "sonarr-api"; };
    "${config.nixarr.stateDir}/secrets/prowlarr.api-key".z = { group = "prowlarr-api"; };
    "${config.nixarr.stateDir}/secrets/bazarr.api-key".z = { group = "bazarr-api"; };
    "${config.nixarr.stateDir}/secrets/seerr.api-key".z = { group = "seerr-api"; };

    "${everythingElsePath}/arr/movies".Z = { mode = "2775"; user = "root"; group = "media"; };
    "${everythingElsePath}/arr/tv".Z = { mode = "2775"; user = "root"; group = "media"; };
    "${everythingElsePath}/qbittorrent/downloads".Z = { mode = "2775"; user = "root"; group = "media"; };

    # Sonarr/Radarr root folders reference bare /tv and /movies from the
    # docker era, but those paths don't exist on the host. Create symlinks
    # so the *arr UIs don't show PermissionError in the root-folder picker.
    # `L+` removes any stale directory (e.g. an empty /tv created by Sonarr's
    # health check stub) and replaces it with the symlink.
    "/tv"."L+".argument = "${everythingElsePath}/arr/tv";
    "/movies"."L+".argument = "${everythingElsePath}/arr/movies";

    # Jellyfin's on-disk library-folder markers ("*.mblink" files, plain
    # text files containing an absolute path) still reference pilab's old
    # docker-internal library paths. If left pointing at a path that
    # doesn't exist, Jellyfin's startup validation silently prunes the
    # whole library (CollectionFolder row + all its AncestorIds hierarchy
    # links, via ON DELETE CASCADE) on every boot. Force-write the correct,
    # real paths every time EVERYTHING_ELSE is mounted so this self-heals
    # instead of breaking again on the next reboot.
    "${arrConfigs}/jellyfin/data/root/default/Movies/movies.mblink".F.argument = "${everythingElsePath}/arr/movies";
    "${arrConfigs}/jellyfin/data/root/default/Shows/tvshows.mblink".F.argument = "${everythingElsePath}/arr/tv";
  };

  # Nothing starts these directly: the mediaserver service below starts them
  # one a minute once EVERYTHING_ELSE is mounted.
  #
  # Additionally, qBittorrent gets a preStart hook (see below): its
  # single-instance guard (its vendored QtLocalPeer) writes a `lockfile`
  # containing its PID into the config dir. The file persists on the
  # EVERYTHING_ELSE drive across reboots, and after a reboot the recorded PID
  # can be reused by any unrelated process. When that happens,
  # qbittorrent-nox takes the hasAnotherInstance() path in main.cpp and exits
  # 0 *silently* (the "Another qBittorrent instance is already running"
  # message only prints when argc == 1, and systemd passes arguments), so the
  # service dies within seconds of being started with no failure
  # anywhere -- only 4 lines in qBittorrent's own file log show the early
  # shutdown. First hit 2026-08-30: the lockfile held PID 3305 from the last
  # pre-reboot run, which the next boot assigned to [kworker/R-btrfs-fixup].
  #
  # systemd already guarantees only one instance of this unit exists, so
  # dropping any stale lockfile before start is safe. Implemented as preStart
  # (not an extra ExecStartPre) because nixpkgs' qbittorrent module defines
  # ExecStartPre as a bare string, which a second definition would clobber.
  systemd.services = lib.recursiveUpdate
    (lib.genAttrs (map (lib.removeSuffix ".service") units) (_: {
      wantedBy = lib.mkForce [ ];
      unitConfig.RequiresMountsFor = requiredMounts;
    }))
    {
      qbittorrent.preStart =
        "${pkgs.coreutils}/bin/rm -f ${qbtConfig}/qBittorrent/config/lockfile";
      # qBittorrent creates download subfolders with the service umask; 0022
      # leaves them 2755, so sonarr/radarr (group media) can read but not
      # move/delete the files they import. 0002 keeps them group-writable.
      qbittorrent.serviceConfig.UMask = "0002";
      # on-failure (not always) so stopping it by hand sticks: qBittorrent has
      # segfaulted under load and otherwise stayed down until started by hand.
      qbittorrent.serviceConfig.Restart = "on-failure";
      qbittorrent.serviceConfig.RestartSec = "10s";
      # A list definition is concatenated with nixpkgs' bare-string
      # ExecStartPre; mkAfter runs it after the store-generated
      # qBittorrent.conf is installed, so the hash never lands in the store.
      qbittorrent.serviceConfig.ExecStartPre = lib.mkAfter [
        (pkgs.writeShellScript "qbittorrent-webui-password" ''
          ${pkgs.gnused}/bin/sed -i \
            "s|@QBT_WEBUI_PASSWORD_PBKDF2@|$(cat ${config.sops.secrets."qbittorrent.password_pbkdf2".path})|" \
            "${qbtConfig}/qBittorrent/config/qBittorrent.conf"
        '')
      ];
      # RKMPP also needs RGA, dma-heaps and DRM (udev rules in ../rockchip-bsp.nix).
      jellyfin.serviceConfig.DeviceAllow = [
        "/dev/rga rw"
        "char-dma_heap rw"
        "char-drm rw"
      ];
      # MPP identifies the SoC from /proc/device-tree/compatible; the module's
      # ProcSubset=pid hides it, and MPP then refuses hevc_rkmpp ("unable to
      # create enc h265 for soc unknown") while h264_rkmpp still works.
      jellyfin.serviceConfig.ProcSubset = lib.mkForce "all";
      # Jellyfin probes with -probesize 1G. On broadcast .ts recordings
      # (EPG/ARIB/data streams) ffprobe then buffers hundreds of MB hunting
      # for stream parameters, and this 2GB board thrashes in zram until it
      # stops answering. 50M still finds every stream in those files.
      jellyfin.environment.JELLYFIN_FFmpeg__probesize = "50M";

      # Mounts EVERYTHING_ELSE and starts the stack, retried every minute until
      # pilab exports it. Once mounted it only checks that pilab still answers:
      # - no answer (pilab down or rebooting): leave the stack alone; the hard
      #   mount freezes it and it carries on once pilab is back;
      # - stale handle (pilab up but not exporting it): stop the stack and
      #   unmount, so it starts afresh once the export is back;
      # - a unit that died meanwhile is started again (one stopped by hand isn't).
      mediaserver = {
        description = "Mount EVERYTHING_ELSE from pilab and start the media stack";
        path = with pkgs; [ coreutils gawk gnugrep util-linux systemd ];
        serviceConfig.Type = "oneshot";
        script = ''
          mp=${everythingElsePath}
          mounted() { awk -v mp="$mp" '$2 == mp { f = 1 } END { exit !f }' /proc/self/mounts; }

          if mounted; then
            if err=$(timeout -s KILL 30 stat --cached=never "$mp/." 2>&1 >/dev/null); then
              for u in ${unitList}; do
                if systemctl is-failed -q "$u"; then
                  echo "$u failed, starting it again"
                  systemctl reset-failed "$u"
                  systemctl start "$u" || true
                  sleep 60
                fi
              done
              exit 0
            fi
            case "$err" in
              *"Stale file handle"*) ;;
              *) echo "pilab isn't answering, leaving the stack to wait for it"; exit 0 ;;
            esac
            echo "pilab stopped exporting EVERYTHING_ELSE: stopping the stack and unmounting"
            systemctl stop ${unitList}
            umount "$mp" || umount -f "$mp"
          fi

          # A failed mount unit would leave the system degraded (and fail any
          # deploy that lands meanwhile) while pilab simply isn't exporting yet.
          if ! systemctl start ${mountUnit}; then
            systemctl reset-failed ${mountUnit}
            echo "pilab isn't exporting EVERYTHING_ELSE yet"
            exit 0
          fi
          # Never let the stack create fresh state on an empty or wrong filesystem.
          if [ ! -d "$mp/arr/configs" ] || [ ! -d "$mp/qbittorrent/config" ]; then
            echo "WARNING: $mp has no arr/configs or qbittorrent/config, unmounting it again"
            systemctl stop ${mountUnit}
            exit 0
          fi

          # systemd-tmpfiles-setup ran at boot, before the mount, so apply the
          # fixups above now. Both nixarr and nixpkgs declare some of the same
          # paths; tmpfiles keeps the first and says so, drop just that notice.
          tmpfiles() {
            systemd-tmpfiles --create "$@" 2> >(grep -v ': Duplicate line for path ' >&2) || true
          }
          # Only what the stack needs before it starts (api-key groups,
          # Jellyfin's .mblink library paths) holds it up: the recursive
          # ownership fixes walk Jellyfin's ~100k artwork files over NFS,
          # 10-20 minutes, so they run once it's up.
          tmpfiles --prefix=${config.nixarr.stateDir}/secrets --prefix=${arrConfigs}/jellyfin/data/root

          # One unit a minute: started together their startup peaks overlap past
          # the 2GB of RAM and the board thrashes in zram until it stops answering.
          systemctl reset-failed ${unitList} 2>/dev/null || true
          for u in ${unitList}; do
            systemctl start "$u" || true
            sleep 60
          done

          tmpfiles
        '';
        # A run can take half an hour; a deploy shouldn't restart (and wait on) it.
        restartIfChanged = false;
      };
    };

  systemd.timers.mediaserver = {
    wantedBy = [ "timers.target" ];
    # OnActiveSec, not OnBootSec: on a deploy the timer would otherwise fire
    # mid-activation.
    timerConfig = {
      OnActiveSec = "1min";
      OnUnitInactiveSec = "1min";
    };
  };
}
