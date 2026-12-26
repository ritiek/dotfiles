# Auto-generated using compose2nix v0.2.3.
{ pkgs, lib, config, homelabMediaPath, ... }:

let
  # Configuration
  webUIPort = 8454;
  internalWebUIPort = 18454;
  videosPath = "${homelabMediaPath}/services/tubearchivist/videos";

  lazyLoadingLib = import ../lib/lazy-loading.nix { inherit pkgs lib; };

  lazyLoadingServices = lazyLoadingLib.mkLazyLoadingServices {
    serviceName = "TubeArchivist";
    dockerServiceName = "tubearchivist";
    inherit webUIPort;
    internalPort = internalWebUIPort;
    requiredMounts = [
      "${homelabMediaPath}/services/tubearchivist"
    ];
    requiredMountPoint = homelabMediaPath;
    idleCheckInterval = "*:0/30";
    # Downloads run without any open connection. Only stop once celery confirms
    # it has no active task; it doesn't answer while still starting up. After a
    # crash with no celery process there is nothing to download either: stop
    # instead of crash-looping (Elasticsearch timeouts) with the stack up.
    stopCommand = ''
      restarts=$(systemctl show -p NRestarts --value docker-tubearchivist.service)
      if { [ "$restarts" -gt 0 ] && ! ${pkgs.docker}/bin/docker top tubearchivist | grep -q celery; } \
        || ${pkgs.docker}/bin/docker exec tubearchivist celery -A task inspect -t 10 active | grep -q -- "- empty -"; then
        systemctl stop docker-compose-tubearchivist-root.target
      else
        echo "Tasks still active (or celery not ready), keeping TubeArchivist running"
      fi
    '';
  };

in
lib.mkMerge [
  lazyLoadingServices
  {
  # Read-only NFSv4 export of the videos for Jellyfin on chocomelt (the
  # TubeArchivist Jellyfin plugin needs the media files locally). mp= keeps it
  # unexported until HOMELAB_MEDIA is mounted, so chocomelt sees the share as
  # unreachable rather than an empty/missing folder; homelab-mount restarts
  # nfs-server after mounting and homelab-unmount stops it before unmounting.
  services.nfs.server = {
    enable = true;
    # 100.64.0.11 = chocomelt's tailnet IP.
    exports = ''
      ${videosPath} 100.64.0.11(ro,no_subtree_check,mp=${homelabMediaPath})
    '';
  };
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 2049 ];

  sops.secrets."compose/tubearchivist.env" = {
    sopsFile = ./stack.env;
    format = "dotenv";
    restartUnits = [
      "docker-archivist-es.service"
      "docker-archivist-redis.service"
      "docker-tubearchivist.service"
    ];
  };

  # Runtime
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };
  virtualisation.oci-containers.backend = "docker";

  # Containers
  virtualisation.oci-containers.containers."archivist-es" = {
    image = "docker.elastic.co/elasticsearch/elasticsearch:9.5.5";
    environmentFiles = [
      config.sops.secrets."compose/tubearchivist.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/tubearchivist/es:/usr/share/elasticsearch/data:rw"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=archivist-es"
      "--network=tubearchivist_default"
    ];
  };
  systemd.services."docker-archivist-es" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "100ms";
      RestartSteps = lib.mkOverride 500 9;
      # The JVM exits 143 on the SIGTERM of an idle stop.
      SuccessExitStatus = "143";
    };
    after = [
      "docker-network-tubearchivist_default.service"
    ];
    requires = [
      "docker-network-tubearchivist_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/tubearchivist/es"
    ];
    partOf = [ "docker-compose-tubearchivist-root.target" ];
    wantedBy = [ "docker-compose-tubearchivist-root.target" ];
  };

  virtualisation.oci-containers.containers."archivist-redis" = {
    image = "redis";
    environmentFiles = [
      config.sops.secrets."compose/tubearchivist.env".path
    ];
    volumes = [
      "tubearchivist_redis:/data:rw"
    ];
    dependsOn = [
      "archivist-es"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=archivist-redis"
      "--network=tubearchivist_default"
    ];
  };
  systemd.services."docker-archivist-redis" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "100ms";
      RestartSteps = lib.mkOverride 500 9;
    };
    after = [
      "docker-network-tubearchivist_default.service"
      "docker-volume-tubearchivist_redis.service"
    ];
    requires = [
      "docker-network-tubearchivist_default.service"
      "docker-volume-tubearchivist_redis.service"
    ];
    partOf = [ "docker-compose-tubearchivist-root.target" ];
    wantedBy = [ "docker-compose-tubearchivist-root.target" ];
  };

  virtualisation.oci-containers.containers."bgutil-provider" = {
    image = "brainicism/bgutil-ytdlp-pot-provider:2.0.2";
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--init"
      "--network-alias=bgutil-provider"
      "--network=tubearchivist_default"
    ];
  };
  systemd.services."docker-bgutil-provider" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "100ms";
      RestartSteps = lib.mkOverride 500 9;
      # Node exits 143 on the SIGTERM of an idle stop.
      SuccessExitStatus = "143";
    };
    after = [ "docker-network-tubearchivist_default.service" ];
    requires = [ "docker-network-tubearchivist_default.service" ];
    partOf = [ "docker-compose-tubearchivist-root.target" ];
    wantedBy = [ "docker-compose-tubearchivist-root.target" ];
  };

  virtualisation.oci-containers.containers."tubearchivist" = {
    image = "bbilly1/tubearchivist:v0.6.1";
    # v0.6.0 dropped HOST_UID/HOST_GID and no longer chowns; run as the
    # owner of cache/ and videos/ instead. run.sh now puts the updated
    # yt-dlp on PYTHONPATH itself.
    user = "1000:1000";
    environment = {
      TA_AUTO_UPDATE_YTDLP = "nightly";
    };
    environmentFiles = [
      config.sops.secrets."compose/tubearchivist.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/tubearchivist/cache:/cache:rw"
      "${homelabMediaPath}/services/tubearchivist/videos:/youtube:rw"
    ];
    ports = [
      "127.0.0.1:${toString internalWebUIPort}:8000/tcp"  # Internal port only
    ];
    dependsOn = [
      "archivist-es"
      "archivist-redis"
      "bgutil-provider"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--add-host=host.docker.internal:host-gateway"
      "--health-cmd=curl -f http://localhost:8000/health"
      "--health-interval=2m0s"
      "--health-retries=3"
      "--health-start-period=30s"
      "--health-timeout=10s"
      "--network-alias=tubearchivist"
      "--network=tubearchivist_default"
    ];
  };
  systemd.services."docker-tubearchivist" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "100ms";
      RestartSteps = lib.mkOverride 500 9;
      # tini exits 143 on the SIGTERM of an idle stop.
      SuccessExitStatus = "143";
    };
    after = [
      "docker-network-tubearchivist_default.service"
    ];
    requires = [
      "docker-network-tubearchivist_default.service"
      "docker-bgutil-provider.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/tubearchivist/cache"
      "${homelabMediaPath}/services/tubearchivist/videos"
    ];
    partOf = [ "docker-compose-tubearchivist-root.target" ];
    wantedBy = [ "docker-compose-tubearchivist-root.target" ];
  };

  # Networks
  systemd.services."docker-network-tubearchivist_default" = {
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStop = "${pkgs.docker}/bin/docker network rm -f tubearchivist_default";
    };
    script = ''
      docker network inspect tubearchivist_default || docker network create tubearchivist_default
    '';
    partOf = [ "docker-compose-tubearchivist-root.target" ];
    wantedBy = [ "docker-compose-tubearchivist-root.target" ];
  };

  # Volumes
  systemd.services."docker-volume-tubearchivist_redis" = {
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      # No `docker volume rm` on stop: redis holds the YouTube cookie, which
      # has to survive idle stops.
      RemainAfterExit = true;
    };
    script = ''
      docker volume inspect tubearchivist_redis || docker volume create tubearchivist_redis
    '';
    partOf = [ "docker-compose-tubearchivist-root.target" ];
    wantedBy = [ "docker-compose-tubearchivist-root.target" ];
  };

  # Root service
  # When started, this will automatically create all resources and start
  # the containers. When stopped, this will teardown all resources.
  systemd.targets."docker-compose-tubearchivist-root" = {
    unitConfig = {
      Description = "Root target generated by compose2nix.";
    };
  };
  }
]
