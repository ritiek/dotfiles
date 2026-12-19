# Auto-generated using compose2nix v0.3.1.
{ pkgs, lib, config, homelabMediaPath, ... }:

let
  webUIPort = 5678;
  internalWebUIPort = 15678;

  lazyLoadingLib = import ../lib/lazy-loading.nix { inherit pkgs lib; };

  lazyLoadingServices = lazyLoadingLib.mkLazyLoadingServices {
    serviceName = "n8n";
    dockerServiceName = "n8n";
    inherit webUIPort;
    internalPort = internalWebUIPort;
    requiredMounts = [
      "${homelabMediaPath}/services/n8n"
    ];
    requiredMountPoint = homelabMediaPath;
    # The worker depends on n8n, postgres and redis, so this starts all four.
    startCommand = "systemctl start docker-n8n-worker.service";
    waitTimeout = 60;
  };
in
lib.mkMerge [
  lazyLoadingServices
  {
  sops.secrets = {
    "compose/n8n.env" = {
      sopsFile = ./stack.env;
      format = "dotenv";
      restartUnits = [
        "docker-n8n.service"
        "docker-n8n-worker.service"
        "docker-n8n-postgres.service"
        "docker-n8n-redis.service"
      ];
    };
  };

  # Runtime
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };
  virtualisation.oci-containers.backend = "docker";

  # Containers
  virtualisation.oci-containers.containers."n8n" = {
    image = "docker.n8n.io/n8nio/n8n:2.50.16";
    environmentFiles = [
      config.sops.secrets."compose/n8n.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/n8n/storage:/home/node/.n8n:rw"
    ];
    ports = [
      "127.0.0.1:${toString internalWebUIPort}:5678/tcp"  # Internal port only
    ];
    dependsOn = [
      "n8n-postgres"
      "n8n-redis"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=n8n"
      "--network=n8n_default"
    ];
    labels = {
      "homepage.description" = "Workflow automations";
      "homepage.group" = "Services";
      "homepage.href" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}";
      "homepage.icon" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}/favicon.ico";
      "homepage.name" = "n8n";
    };
  };
  systemd.services."docker-n8n" = {
    serviceConfig = {
      Restart = lib.mkOverride 90 "always";
      RestartMaxDelaySec = lib.mkOverride 90 "1m";
      RestartSec = lib.mkOverride 90 "100ms";
      RestartSteps = lib.mkOverride 90 9;
      # Node exits 143 on the SIGTERM of an idle stop.
      SuccessExitStatus = "143";
    };
    after = [
      "docker-network-n8n_default.service"
    ];
    requires = [
      "docker-network-n8n_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/n8n/storage"
    ];
    partOf = [ "docker-compose-n8n-root.target" ];
    wantedBy = [ "docker-compose-n8n-root.target" ];
  };
  virtualisation.oci-containers.containers."n8n-worker" = {
    image = "docker.n8n.io/n8nio/n8n:2.50.16";
    environmentFiles = [
      config.sops.secrets."compose/n8n.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/n8n/storage:/home/node/.n8n:rw"
    ];
    cmd = [ "worker" ];
    dependsOn = [
      "n8n"
      "n8n-postgres"
      "n8n-redis"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=n8n-worker"
      "--network=n8n_default"
    ];
  };
  systemd.services."docker-n8n-worker" = {
    serviceConfig = {
      Restart = lib.mkOverride 90 "always";
      RestartMaxDelaySec = lib.mkOverride 90 "1m";
      RestartSec = lib.mkOverride 90 "100ms";
      RestartSteps = lib.mkOverride 90 9;
      # Node exits 143 on the SIGTERM of an idle stop.
      SuccessExitStatus = "143";
    };
    after = [
      "docker-network-n8n_default.service"
    ];
    requires = [
      "docker-network-n8n_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/n8n/storage"
    ];
    partOf = [ "docker-compose-n8n-root.target" ];
    wantedBy = [ "docker-compose-n8n-root.target" ];
  };
  virtualisation.oci-containers.containers."n8n-postgres" = {
    image = "postgres:16";
    environmentFiles = [
      config.sops.secrets."compose/n8n.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/n8n/db:/var/lib/postgresql/data:rw"
      "${homelabMediaPath}/services/n8n/init-data.sh:/docker-entrypoint-initdb.d/init-data.sh:rw"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--health-cmd=pg_isready -h localhost -U n8n-the-admin-way -d n8nlikesdb"
      "--health-interval=5s"
      "--health-retries=10"
      "--health-timeout=5s"
      "--network-alias=postgres"
      "--network=n8n_default"
    ];
  };
  systemd.services."docker-n8n-postgres" = {
    serviceConfig = {
      Restart = lib.mkOverride 90 "always";
      RestartMaxDelaySec = lib.mkOverride 90 "1m";
      RestartSec = lib.mkOverride 90 "100ms";
      RestartSteps = lib.mkOverride 90 9;
    };
    after = [
      "docker-network-n8n_default.service"
    ];
    requires = [
      "docker-network-n8n_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/n8n/db"
      "${homelabMediaPath}/services/n8n/init-data.sh"
    ];
    partOf = [ "docker-compose-n8n-root.target" ];
    wantedBy = [ "docker-compose-n8n-root.target" ];
  };
  virtualisation.oci-containers.containers."n8n-redis" = {
    image = "redis:6-alpine";
    environmentFiles = [
      config.sops.secrets."compose/n8n.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/n8n/redis:/data:rw"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--health-cmd=redis-cli ping"
      "--health-interval=5s"
      "--health-retries=10"
      "--health-timeout=5s"
      "--network-alias=redis"
      "--network=n8n_default"
    ];
  };
  systemd.services."docker-n8n-redis" = {
    serviceConfig = {
      Restart = lib.mkOverride 90 "always";
      RestartMaxDelaySec = lib.mkOverride 90 "1m";
      RestartSec = lib.mkOverride 90 "100ms";
      RestartSteps = lib.mkOverride 90 9;
    };
    after = [
      "docker-network-n8n_default.service"
    ];
    requires = [
      "docker-network-n8n_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/n8n/redis"
    ];
    partOf = [ "docker-compose-n8n-root.target" ];
    wantedBy = [ "docker-compose-n8n-root.target" ];
  };

  # Networks
  systemd.services."docker-network-n8n_default" = {
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStop = "${pkgs.docker}/bin/docker network rm -f n8n_default";
    };
    script = ''
      docker network inspect n8n_default || docker network create n8n_default
    '';
    partOf = [ "docker-compose-n8n-root.target" ];
    wantedBy = [ "docker-compose-n8n-root.target" ];
  };

  # Root service
  # When started, this will automatically create all resources and start
  # the containers. When stopped, this will teardown all resources.
  systemd.targets."docker-compose-n8n-root" = {
    unitConfig = {
      Description = "Root target generated by compose2nix.";
    };
  };
  }
]
