# Auto-generated using compose2nix v0.2.3.
{ pkgs, lib, config, homelabMediaPath, ... }:

let
  webUIPort = 2283;
  # Single source of truth for the immich_default bridge.
  #
  # Left to itself, Docker allocates this network's subnet dynamically out of
  # the daemon pool declared in machines/pilab/default.nix
  # (`default-address-pools`, base 10.240.0.0/12, size 24), so the third octet
  # depends on the order networks happen to be created in. Pinning it means the
  # gateway address is stable and can be named exactly in
  # IMMICH_TRUSTED_PROXIES below instead of trusting the whole /12.
  #
  # Docker hands out the lowest free /24 from that pool, so the pin sits at the
  # far end of it: a low pin (it used to be .11) gets taken by another stack
  # whenever immich_default is recreated, and creation then fails with
  # "Pool overlaps".
  immichNetwork = {
    subnet = "10.240.255.0/24";
    gateway = "10.240.255.1";
  };
in
{
  sops.secrets."compose/immich.env" = {
    sopsFile = ./stack.env;
    format = "dotenv";
    restartUnits = [
      "docker-immich_machine_learning.service"
      "docker-immich_postgres.service"
      "docker-immich_redis.service"
      "docker-immich.service"
    ];
  };

  # Runtime
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };
  virtualisation.oci-containers.backend = "docker";

  # Containers
  virtualisation.oci-containers.containers."immich_machine_learning" = {
    image = "ghcr.io/immich-app/immich-machine-learning:release";
    environment = {
      "TZ" = "Asia/Kolkata";
    };
    environmentFiles = [
      config.sops.secrets."compose/immich.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/immich/model-cache:/cache:rw"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=immich-machine-learning"
      "--network=immich_default"
    ];
    labels = {
      "homepage.description" = "Photos backup";
      "homepage.group" = "Services";
      "homepage.href" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}";
      "homepage.icon" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}/favicon.ico";
      "homepage.name" = "Immich";
    };
  };
  systemd.services."docker-immich_machine_learning" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "5s";
      RestartSteps = lib.mkOverride 500 9;
    };
    after = [
      "docker-network-immich_default.service"
    ];
    requires = [
      "docker-network-immich_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/immich/model-cache"
    ];
  };
  virtualisation.oci-containers.containers."immich_postgres" = {
    # The -upgrade variant pg_upgrades the old pg14 cluster into pgdata/19 on
    # first start and archives it to pgdata/14.bak.
    image = "ghcr.io/immich-app/postgres:19-vectorchord1.5.0-upgrade";
    environment = {
      "TZ" = "Asia/Kolkata";
    };
    environmentFiles = [
      config.sops.secrets."compose/immich.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/immich/pgdata:/var/lib/postgresql/data:rw"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=database"
      "--network=immich_default"
    ];
  };
  systemd.services."docker-immich_postgres" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "5s";
      RestartSteps = lib.mkOverride 500 9;
    };
    after = [
      "docker-network-immich_default.service"
    ];
    requires = [
      "docker-network-immich_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/immich/pgdata"
    ];
  };
  virtualisation.oci-containers.containers."immich_redis" = {
    image = "docker.io/valkey/valkey:9@sha256:3add1a336a920ea54770a001ab6feb3da5fceea96a40373a3a2cd469b815f0b7";
    environmentFiles = [
      config.sops.secrets."compose/immich.env".path
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=redis"
      "--network=immich_default"
    ];
  };
  systemd.services."docker-immich_redis" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "5s";
      RestartSteps = lib.mkOverride 500 9;
    };
    after = [
      "docker-network-immich_default.service"
    ];
    requires = [
      "docker-network-immich_default.service"
    ];
  };
  virtualisation.oci-containers.containers."immich" = {
    image = "ghcr.io/immich-app/immich-server:release";
    environment = {
      "TZ" = "Asia/Kolkata";
      # Without this, Immich's Express layer ignores the X-Forwarded-* headers
      # that the clawsiecats nginx vhost sets, and attributes every request to
      # the proxy instead of the real client.
      #
      # The value is the Docker bridge gateway, NOT clawsiecats' tailnet IP:
      # port 2283 is published via docker-proxy, so connections are SNATed and
      # the container observes every external peer as the gateway (verified by
      # reading /proc/net/tcp6 inside the container during a live request --
      # remote was the immich_default gateway).
      #
      # The exact gateway, not a wide range: the subnet is pinned in the
      # `immichNetwork` binding at the top of this file and enforced by the
      # docker-network-immich_default unit below, so this stays correct across
      # network recreation without trusting every container on the host.
      "IMMICH_TRUSTED_PROXIES" = immichNetwork.gateway;
    };
    environmentFiles = [
      config.sops.secrets."compose/immich.env".path
    ];
    volumes = [
      "/etc/localtime:/etc/localtime:ro"
      "${homelabMediaPath}/services/immich/photos:/usr/src/app/upload:rw"
      "${homelabMediaPath}/services/immich/cache:/cache:rw"
    ];
    ports = [
      "${toString webUIPort}:2283/tcp"
    ];
    dependsOn = [
      "immich_postgres"
      "immich_redis"
      "immich_machine_learning"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=immich-server"
      "--network=immich_default"
    ];
  };
  systemd.services."docker-immich" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "5s";
      RestartSteps = lib.mkOverride 500 9;
    };
    after = [
      "docker-network-immich_default.service"
    ];
    requires = [
      "docker-network-immich_default.service"
    ];
    unitConfig.RequiresMountsFor = [
      "/etc/localtime"
      "${homelabMediaPath}/services/immich/photos"
      "${homelabMediaPath}/services/immich/cache"
    ];
  };

  # Networks
  systemd.services."docker-network-immich_default" = {
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStop = "${pkgs.docker}/bin/docker network rm -f immich_default";
    };
    script = ''
      # Recreate the network if its subnet drifts from the pinned value above,
      # otherwise `inspect` short-circuits and a previously auto-allocated
      # subnet would survive forever.
      want="${immichNetwork.subnet}"
      have="$(docker network inspect -f '{{range .IPAM.Config}}{{.Subnet}}{{end}}' immich_default 2>/dev/null || true)"
      if [ "$have" != "$want" ]; then
        [ -n "$have" ] && docker network rm -f immich_default
        docker network create \
          --subnet="${immichNetwork.subnet}" \
          --gateway="${immichNetwork.gateway}" \
          immich_default
      fi
    '';
    partOf = [ "docker-compose-immich-root.target" ];
    wantedBy = [ "docker-compose-immich-root.target" ];
  };

  # Root service
  # When started, this will automatically create all resources and start
  # the containers. When stopped, this will teardown all resources.
  systemd.targets."docker-compose-immich-root" = {
    unitConfig = {
      Description = "Root target generated by compose2nix.";
    };
  };
}
