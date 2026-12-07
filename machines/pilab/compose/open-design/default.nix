# Hand-written in the compose2nix style used by sibling services in this
# directory, but without a sops-managed stack.env: OpenDesign needs no
# secret here because OD_DISABLE_API_AUTH=1 is set below (see rationale).

{ pkgs, lib, config, homelabMediaPath, ... }:

let
  webUIPort = 7456;
in
{
  # Runtime
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };
  virtualisation.oci-containers.backend = "docker";

  # Containers
  virtualisation.oci-containers.containers."open-design" = {
    # Built locally from ghcr.io/nexu-io/od:<version> + libc6-compat (see the
    # open-design-image-build service below) so the glibc-linked
    # vela-cli-linux-arm64 binary can actually run on this Alpine image.
    image = "open-design-local:latest";
    # The image's own user is uid 1001, which on the host is immi. Run as 1000
    # so files written into the data bind mount belong to ritiek.
    user = "1000:1000";
    environment = {
      NODE_ENV = "production";
      NODE_OPTIONS = "--max-old-space-size=192";
      OD_BIND_HOST = "0.0.0.0";
      OD_PORT = toString webUIPort;
      OD_WEB_PORT = toString webUIPort;
      # Upstream has no wildcard; "*" is patched in by open-design-image-build.
      # Without it od mcp (no Origin header) is rejected for any Host that
      # isn't loopback/RFC1918, i.e. every tailnet client.
      OD_ALLOWED_ORIGINS = "*";
      # od mcp's stdio client has no code path to send an Authorization
      # header, so an enforced OD_API_TOKEN would 401 every MCP tool call
      # from other hosts. Tailscale (this host is only reachable via
      # pilab.lion-zebra.ts.net) is the trust boundary instead, matching
      # upstream's own guidance for deployments behind an already-trusted
      # private network.
      OD_DISABLE_API_AUTH = "1";
      # "vela" (AMR) drives OpenDesign's own hosted generation runtime
      # (start_run/Cloud sign-in). It ships as the @powerformer/vela-cli
      # npm package, not inside the od image, and is installed into the
      # open-design-vela volume by the oneshot service below. Prepend it
      # to the image's normal Alpine PATH rather than replacing it.
      PATH = "/mnt/host-vela/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin";
      VELA_BIN = "/mnt/host-vela/bin/vela";
    };
    volumes = [
      "${homelabMediaPath}/services/open-design/data:/app/.od"
      "open-design-vela:/mnt/host-vela:ro"
    ];
    ports = [
      "${toString webUIPort}:${toString webUIPort}/tcp"
    ];
    log-driver = "journald";
    autoStart = false;
    # dependsOn only wires up other oci-containers.containers entries;
    # the image-build step is a plain systemd oneshot, so it's added to
    # after/requires below instead.
    dependsOn = [
      "open-design-vela-install"
    ];
    extraOptions = [
      "--network-alias=open-design"
      "--network=open-design_open-design-net"
    ];
    labels = {
      "homepage.description" = "AI design tool (MCP daemon)";
      "homepage.group" = "Services";
      "homepage.href" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}";
      "homepage.icon" = "http://pilab.lion-zebra.ts.net:${toString webUIPort}/app-icon.png";
      "homepage.name" = "OpenDesign";
    };
  };
  systemd.services."docker-open-design" = {
    serviceConfig = {
      Restart = lib.mkOverride 90 "always";
      RestartMaxDelaySec = lib.mkOverride 90 "1m";
      RestartSec = lib.mkOverride 90 "100ms";
      RestartSteps = lib.mkOverride 90 9;
    };
    after = [
      "docker-network-open-design_open-design-net.service"
      "docker-open-design-vela-install.service"
      "open-design-image-build.service"
    ];
    requires = [
      "docker-network-open-design_open-design-net.service"
      "docker-open-design-vela-install.service"
      "open-design-image-build.service"
    ];
    unitConfig.RequiresMountsFor = [
      "${homelabMediaPath}/services/open-design/data"
    ];
  };

  # One-shot: build open-design-local:latest from the upstream od image plus
  # libc6-compat. The upstream ghcr.io/nexu-io/od image is plain Alpine
  # (musl); vela-cli's arm64/x64 native binaries are glibc-linked, so they
  # fail with ENOENT (missing /lib/ld-linux-*.so) without this. Matches
  # upstream's own deploy/Dockerfile.local approach for mounted host CLIs.
  systemd.services."open-design-image-build" = {
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      docker build -t open-design-local:latest - <<'EOF'
      FROM ghcr.io/nexu-io/od:0.27.1
      USER root
      RUN apk add --no-cache libc6-compat
      # OD_ALLOWED_ORIGINS="*" allows every origin/host; grep fails the build
      # if upstream renames these functions.
      RUN cd /app/apps/daemon/dist \
       && sed -i \
          -e 's/^export function configuredAllowedOrigins(.*{$/&\n    if (env.OD_ALLOWED_ORIGINS?.trim() === "*") return [];/' \
          -e 's/^export function isAllowedBrowserOrigin(.*{$/&\n    if (process.env.OD_ALLOWED_ORIGINS?.trim() === "*") return true;/' \
          -e 's/^export function isLocalSameOrigin(.*{$/&\n    if (env.OD_ALLOWED_ORIGINS?.trim() === "*") return true;/' \
          origin-validation.js \
       && test "$(grep -c 'OD_ALLOWED_ORIGINS?.trim() === "\*"' origin-validation.js)" = 3
      # This is served over plain http on the tailnet, i.e. not a secure
      # context, where browsers do not define crypto.randomUUID. The
      # onboarding invite step calls it unguarded and the app dies during
      # hydration, so shim it as the first thing in <head>, ahead of every
      # (async) app chunk element the parser reaches.
      RUN grep -q 'crypto.randomUUID=' /app/apps/web/out/index.html \
       || sed -i 's#<head>#<head><script>if(!globalThis.crypto||!crypto.randomUUID)crypto.randomUUID=function(){var b=crypto.getRandomValues(new Uint8Array(16));b[6]=b[6]%16+64;b[8]=b[8]%64+128;var h="";for(var i=0;i<16;i++)h+=(i==4||i==6||i==8||i==10?"-":"")+("0"+b[i].toString(16)).slice(-2);return h};</script>#' /app/apps/web/out/index.html; \
       grep -q 'crypto.randomUUID=' /app/apps/web/out/index.html
      # This instance is used for browsing projects only; AI runs over the MCP
      # daemon instead. With agentId "amr" and no cloud account every route is
      # bounced to /onboarding (which is a cloud sign-in wall), so drop those
      # forced redirects. Anchored on the argument string, not the minified
      # callee name, and the build fails if the pattern ever disappears.
      RUN cd /app/apps/web/out/_next/static/chunks \
       && sed -i -E 's/[A-Za-z_$][A-Za-z0-9_$]*\(\{kind:"home",view:"onboarding"\},\{replace:!0\}\)/void 0/g' *.js \
       && ! grep -q 'view:"onboarding"},{replace:!0}' *.js
      USER open-design
      EOF
    '';
    after = [ "docker.service" ];
    requires = [ "docker.service" ];
  };

  # One-shot: install the vela CLI into a named volume so it can be
  # mounted read-only into the open-design container (see PATH/VELA_BIN
  # above). Re-running is harmless and cheap (npm no-ops if unchanged);
  # bump the image tag or rerun manually to pick up a newer vela-cli.
  virtualisation.oci-containers.containers."open-design-vela-install" = {
    image = "node:24-alpine";
    entrypoint = "sh";
    cmd = [
      "-c"
      "npm install --global --prefix /vela @powerformer/vela-cli"
    ];
    volumes = [
      "open-design-vela:/vela"
    ];
    log-driver = "journald";
    autoStart = false;
    extraOptions = [
      "--network-alias=open-design-vela-install"
      "--network=open-design_open-design-net"
    ];
  };
  systemd.services."docker-open-design-vela-install" = {
    serviceConfig = {
      Type = lib.mkOverride 90 "oneshot";
      RemainAfterExit = lib.mkOverride 90 true;
      # npm registry fetch can take a while on first run.
      TimeoutStartSec = lib.mkOverride 90 "300s";
    };
    after = [
      "docker-network-open-design_open-design-net.service"
    ];
    requires = [
      "docker-network-open-design_open-design-net.service"
    ];
  };

  # Networks
  systemd.services."docker-network-open-design_open-design-net" = {
    path = [ pkgs.docker ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStop = "${pkgs.docker}/bin/docker network rm -f open-design_open-design-net";
    };
    script = ''
      docker network inspect open-design_open-design-net || docker network create open-design_open-design-net --driver=bridge
    '';
    partOf = [ "docker-compose-open-design-root.target" ];
    wantedBy = [ "docker-compose-open-design-root.target" ];
  };

  # Root service
  systemd.targets."docker-compose-open-design-root" = {
    unitConfig = {
      Description = "Root target generated by compose2nix.";
    };
  };
}
