# Auto-generated using compose2nix v0.2.3.
{ pkgs, lib, config, homelabMediaPath, ... }:

let
  webUIPort = 3033;
  # The image's Forgejo is built with Go 1.26, where x/crypto leaves out
  # ssh-mldsa44-ed25519. Nixpkgs' Go 1.27 build keeps it, so the built-in SSH
  # server can use ML-DSA host and user keys.
  forgejoPq =
    (pkgs.callPackage
      (import (pkgs.path + "/pkgs/by-name/fo/forgejo/generic.nix") {
        lts = false;
        version = "17.0.5";
        hash = "sha256-tl0CDBu7p/Ndjc7LrG38OTzF9ZZL/vLapU+MQNmC8o0=";
        npmDepsHash = "sha256-DpKuQ+jVijX0BdldFjkS+8nseJ5DXR4xw+PHGBwHKLQ=";
        vendorHash = "sha256-ijZs27g3zv1ND1dcxhEzAZSoZWcOP0OTI7lvqhRNrwA=";
      })
      { })
    .overrideAttrs (old: {
      doCheck = false;
      patches = pkgs.lib.filter (p: (p.name or "") != "go_1_27.patch") old.patches;
    });
in
{
  sops.secrets."compose/forgejo.env" = {
    sopsFile = ./stack.env;
    format = "dotenv";
    restartUnits = [
      "docker-forgejo.service"
      "docker-forgejo-db.service"
    ];
  };

  # Runtime
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };
  virtualisation.oci-containers.backend = "docker";

  # Containers
  virtualisation.oci-containers.containers."forgejo" = {
    image = "codeberg.org/forgejo/forgejo:17.0.5";
    environmentFiles = [
      config.sops.secrets."compose/forgejo.env".path
    ];
    # Forgejo 17 defaults to "session", which collides with Flask apps on the same host.
    environment.FORGEJO__session__COOKIE_NAME = "i_like_gitea";
    # Clone URLs shown in the UI; SSH_PORT is the published host port (the
    # built-in SSH server listens on 2222 inside the container).
    environment.FORGEJO__server__ROOT_URL = "http://pilab.lion-zebra.ts.net:${toString webUIPort}/";
    environment.FORGEJO__server__DOMAIN = "pilab.lion-zebra.ts.net";
    environment.FORGEJO__server__SSH_DOMAIN = "pilab.lion-zebra.ts.net";
    environment.FORGEJO__server__SSH_PORT = "3022";
    environment.FORGEJO__server__START_SSH_SERVER = "true";
    environment.FORGEJO__server__SSH_LISTEN_PORT = "2222";
    # Keep the old host keys beside the new ML-DSA one for older clients.
    environment.FORGEJO__server__SSH_SERVER_HOST_KEYS = "/data/gitea/ssh/forgejo_host_mldsa44_ed25519_key,/data/gitea/ssh/forgejo_host_ed25519_key,/data/gitea/ssh/forgejo_host_rsa_key";
    volumes = [
      "/etc/localtime:/etc/localtime:ro"
      "/etc/timezone:/etc/timezone:ro"
      "${homelabMediaPath}/services/forgejo/server:/data:rw"
      "${forgejoPq}/bin/forgejo:/app/gitea/gitea:ro"
    ];
    ports = [
      "${toString webUIPort}:3033/tcp"
      "3022:2222/tcp"
    ];
    dependsOn = [
      "forgejo-db"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--add-host=host.docker.internal:host-gateway"
      "--dns=${lib.head (lib.splitString "/" config.virtualisation.docker.daemon.settings.bip)}"
      "--network-alias=server"
      "--network=forgejo_forgejo"
      "--volume=/nix/store:/nix/store:ro"
    ];
    labels = {
      "homepage.description" = "Git in a forge";
      "homepage.group" = "Services";
      "homepage.href" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}";
      "homepage.icon" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}/assets/img/favicon.svg";
      "homepage.name" = "Forgejo";
    };
  };
  systemd.services."docker-forgejo" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "100ms";
      RestartSteps = lib.mkOverride 500 9;
    };
    after = [
      "docker-network-forgejo_forgejo.service"
    ];
    requires = [
      "docker-network-forgejo_forgejo.service"
    ];
    unitConfig.RequiresMountsFor = [
      "/etc/localtime"
      "/etc/timezone"
      "${homelabMediaPath}/services/forgejo/server"
    ];
  };
  virtualisation.oci-containers.containers."forgejo-db" = {
    image = "postgres:18";
    environmentFiles = [
      config.sops.secrets."compose/forgejo.env".path
    ];
    volumes = [
      "${homelabMediaPath}/services/forgejo/db-18:/var/lib/postgresql:rw"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=db"
      "--network=forgejo_forgejo"
    ];
  };
  systemd.services."docker-forgejo-db" = {
    serviceConfig = {
      Restart = lib.mkOverride 500 "always";
      RestartMaxDelaySec = lib.mkOverride 500 "1m";
      RestartSec = lib.mkOverride 500 "100ms";
      RestartSteps = lib.mkOverride 500 9;
    };
    after = [
      "docker-network-forgejo_forgejo.service"
    ];
    requires = [
      "docker-network-forgejo_forgejo.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/forgejo/db-18"
    ];
  };

  # Networks
  systemd.services."docker-network-forgejo_forgejo" = {
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStop = "${pkgs.docker}/bin/docker network rm -f forgejo_forgejo";
    };
    script = ''
      docker network inspect forgejo_forgejo || docker network create forgejo_forgejo
    '';
    partOf = [ "docker-compose-forgejo-root.target" ];
    wantedBy = [ "docker-compose-forgejo-root.target" ];
  };

  # Root service
  # When started, this will automatically create all resources and start
  # the containers. When stopped, this will teardown all resources.
  systemd.targets."docker-compose-forgejo-root" = {
    unitConfig = {
      Description = "Root target generated by compose2nix.";
    };
  };
}
