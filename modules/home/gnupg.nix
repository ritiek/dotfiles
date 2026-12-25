{ config, pkgs, lib, ... }:
{
  # At boot, importGpgKeys runs before /run/user/$UID exists, so gpg spawns
  # keyboxd/gpg-agent with sockets in ~/.gnupg. That keyboxd holds
  # pubring.db.lock forever and every later gpg (sops) hangs waiting on it.
  # Only kill in that case so a `switch` mid-session keeps the real agent.
  home.activation.killBootGpgDaemons = lib.hm.dag.entryAfter [ "importGpgKeys" ] ''
    if [ ! -d "/run/user/$(id -u)" ]; then
      run ${config.programs.gpg.package}/bin/gpgconf --kill keyboxd gpg-agent
    fi
  '';

  services.gpg-agent = {
    enable = true;
    # enableExtraSocket = true;
    enableSshSupport = false;
    sshKeys = [
      "5093E5BC80A747932DDBE3400EF3B45E3546EDCE"
    ];
    # pinentryPackage = pkgs.pinentry-curses;
    pinentry.package = pkgs.pinentry-gnome3;
  };
  # GnuPG 2.5.3 renamed --supervised, which home-manager still passes.
  systemd.user.services.gpg-agent.Service.ExecStart =
    lib.mkIf (lib.versionAtLeast config.programs.gpg.package.version "2.5.3")
      (lib.mkForce "${config.programs.gpg.package}/bin/gpg-agent --deprecated-supervised");
  # pinentry-gnome3 needs gcr's D-Bus system prompter outside GNOME, else it
  # falls back to curses and silently cancels when there is no TTY.
  # GCR 3 (it ships the prompter; gcr_4 does not): `gcr_3` in newer nixpkgs,
  # plain `gcr` in the older pins (switchboard, zerostash).
  home.packages = [ (pkgs.gcr_3 or pkgs.gcr) ];
  programs.gpg = {
    enable = true;
    # 2.4 has no post-quantum encryption. Missing from switchboard's older nixpkgs.
    package = pkgs.gnupg_25_experimental or pkgs.gnupg;
    publicKeys = [
      {
        # Ritiek Malhotra <ritiekmalhotra123@gmail.com>
        source = (pkgs.fetchurl {
          url = "https://keys.openpgp.org/vks/v1/by-fingerprint/66FF60997B04845FF4C0CB4FEB6FC9F9FC964257";
          sha256 = "sha256-s/eqNwkODO557A5YNnjlQCWtxjFokULF2J+aWaX414k=";
        });
        trust = 5;
      }
    ] ++ lib.optional (pkgs ? gnupg_25_experimental) {
      # sops recipient: X25519 half on the YubiKey, Kyber half in ~/.gnupg. To decrypt on
      # a new machine, run the "Restore" command from the rbw note "GPG PQ Kyber half (sops)".
      source = ./sops-pq.asc;
      trust = 5;
    };
  };
}
