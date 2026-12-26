# `docker run` exits 143 (SIGTERM) or 137 (SIGKILL after a slow stop) when its
# container is stopped. Without this, every idle-stopped app counts as a failed
# unit, and one stopping during a deploy makes deploy-rs roll it back.
{ config, lib, ... }:

{
  systemd.services = lib.mapAttrs' (name: _:
    lib.nameValuePair "docker-${name}" {
      serviceConfig.SuccessExitStatus = "137 143";
    }) config.virtualisation.oci-containers.containers;
}
