# OpenChamber's web server, for driving this machine's OpenCode from the desktop app (./default.nix)
# on another one. The firewalls only let the tailnet reach it. Add it there with the link from:
#   openchamber connect-url --kind hub --port 3050 --server http://<host>.lion-zebra.ts.net:3050
{ config, hostName, inputs, lib, pkgs, ... }:
let
  openchamber = inputs.openchamber.packages.${pkgs.stdenv.hostPlatform.system}.openchamber.override {
    # Baseline on the CPUs without AVX2.
    inherit (pkgs) bun;
    # Our wrapped opencode, which exports the API keys. OpenChamber also restarts a running service
    # that is older than this one.
    opencodeCli = config.programs.opencode.package;
  };

  # Share sessions with the TUI. OpenChamber writes this file too, so merge into it.
  settings = pkgs.writeShellScript "openchamber-settings" ''
    f="$HOME/.config/openchamber/settings.json"
    ${pkgs.coreutils}/bin/mkdir -p "''${f%/*}"
    [ -s "$f" ] || echo '{}' > "$f"
    tmp=$(${pkgs.coreutils}/bin/mktemp "$f.XXXXXX")
    ${pkgs.jq}/bin/jq '.useGlobalOpenCodeService = true' "$f" > "$tmp" && ${pkgs.coreutils}/bin/mv -f "$tmp" "$f"
    ${pkgs.coreutils}/bin/rm -f "$tmp"
  '';
in
{
  sops.secrets."openchamber.ui_password".sopsFile =
    ./../../../machines/${lib.removeSuffix "-usb" hostName}/home/${config.home.username}/openchamber/secrets.yaml;

  home.packages = [ openchamber ];

  systemd.user.services.openchamber = {
    Unit = {
      Description = "OpenChamber web server";
      After = [ "sops-nix.service" ];
    };
    Service = {
      Environment = "OPENCHAMBER_UI_PASSWORD_FILE=${config.sops.secrets."openchamber.ui_password".path}";
      ExecStartPre = settings;
      ExecStart = "${lib.getExe openchamber} serve --host 0.0.0.0 --port 3050 --foreground";
      Restart = "on-failure";
      RestartSec = 5;
      # Leave the OpenCode service it may have started, and the sessions in it, running.
      KillMode = "process";
      # First to go when the small machines run out of memory.
      OOMScoreAdjust = 500;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
