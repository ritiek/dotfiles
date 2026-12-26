{ config, lib, pkgs, ... }:
let
  # A machine is in here once its public host key file is. Only add the file when the
  # machine itself has the key: every other machine then refuses its other host keys.
  hostKeyFile = host: ./../machines/${host}/ssh_host_mldsa44_ed25519_key.pub;
  pqHosts = lib.filter (host: builtins.pathExists (hostKeyFile host))
    (lib.attrNames (builtins.readDir ./../machines));
  hostNames = host: [ "${host}.lion-zebra.ts.net" ]
    ++ lib.optional (host == "switchwrt") "192.168.3.1";
in
{
  sops.secrets."tailscale.authkey" = {};

  services.tailscale = {
    enable = true;
    openFirewall = true;
    authKeyFile = config.sops.secrets."tailscale.authkey".path;
    useRoutingFeatures = "both";
    extraSetFlags = [ "--operator=ritiek" ];
    extraUpFlags = [
      "--login-server=https://controlplane.clawsiecats.omg.lol"
      "--advertise-exit-node"
      "--reset"
    ];
  };

  systemd.services.tailscaled.serviceConfig = {
    OOMScoreAdjust = -1000;
    Restart = "always";
  };

  programs.ssh = {
    knownHosts = lib.genAttrs pqHosts (host: {
      hostNames = hostNames host;
      publicKeyFile = hostKeyFile host;
    }) // {
      # Forgejo's built-in SSH server on pilab (port 3022), not pilab's system sshd.
      forgejo = {
        hostNames = [ "[pilab.lion-zebra.ts.net]:3022" ];
        publicKeyFile = ./../machines/pilab/forgejo_ssh_host_mldsa44_ed25519_key.pub;
      };
    };
    # Required, not just preferred: otherwise a forged ed25519 host key still gets through.
    # OpenSSH before 10.6 doesn't know the name and would refuse to run at all.
    extraConfig = lib.mkIf (lib.versionAtLeast config.programs.ssh.package.version "10.6") ''
      Host ${lib.concatStringsSep " " (lib.concatMap hostNames pqHosts)}
        HostKeyAlgorithms ssh-mldsa44-ed25519
    '';
  };

  boot.kernel.sysctl = {
    "net.core.rmem_max" = 7500000;
    "net.core.wmem_max" = 7500000;
  };
}
