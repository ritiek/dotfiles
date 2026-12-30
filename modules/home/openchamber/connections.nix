# Which machines the laptops' desktop apps connect to, without pairing them by hand.
{ hostName, lib, pkgs }:
let
  servers = [ "airbook" "alcove" "keyberry" "mishy" "pilab" ];
  # SHA-256 of each laptop's token (openchamber.client_token in its secrets). Removing one here
  # revokes that laptop on every server.
  clients = {
    airbook = "5c26cad3310f0b58e6c6d77eba98a700febac59cd9fbdb63e77fb892d30fbd49";
    mishy = "60cb8621cabfd0bec9ddfc1eb0e18b31fef9eecc549eb9134a4d1a9404abe1fd";
  };

  declaredClients = lib.mapAttrsToList (name: tokenHash: {
    # Credentials a server issues to a client end with its id, so a new token gets a new one.
    id = "nix-${name}-${builtins.substring 0 8 tokenHash}";
    label = name;
    inherit tokenHash;
    clientKind = "desktop";
    dedupeKey = "nix:${name}";
  }) (removeAttrs clients [ hostName ]);

  declaredHosts = map (name: {
    id = "nix-${name}";
    label = name;
    url = "http://${name}.lion-zebra.ts.net:3050/";
  }) (lib.remove hostName servers);

  edit = ''
    set -euo pipefail
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.jq ]}
    dir="$HOME/.config/openchamber"
    edit() {
      f="$dir/$1"
      shift
      tmp=$(mktemp "$f.XXXXXX")
      jq "$@" "$f" > "$tmp" && mv -f "$tmp" "$f"
      rm -f "$tmp"
    }
  '';
in
{
  # Lets the laptops above in. Clients paired by hand are left alone.
  accept = pkgs.writeShellScript "openchamber-accept-clients" ''
    ${edit}
    mkdir -p "$dir"
    [ -s "$dir/remote-clients.json" ] || (umask 077; echo '{"version":1,"clients":[]}' > "$dir/remote-clients.json")
    edit remote-clients.json --argjson declared ${lib.escapeShellArg (builtins.toJSON declaredClients)} '
      .clients as $old
      | .clients = [$old[] | . as $c | select((.id | startswith("nix-") | not) or any($declared[]; .id == $c.id))]
        + [$declared[] | . as $d | select(any($old[]; .id == $d.id) | not) | . + {createdAt: (now | todate)}]
    '
  '';

  # The app adds desktopHosts to its machines when it starts, each id once: one removed in the app
  # stays removed.
  connect = tokenFile: pkgs.writeShellScript "openchamber-connect" ''
    ${edit}
    [ -s "$dir/settings.json" ] && [ -r ${tokenFile} ] || exit 0
    known=$(jq -c '[.nodes[]?.windows[]?.url]' "$dir/nodes/nodes.json" 2>/dev/null || echo '[]')
    edit settings.json --argjson known "$known" --rawfile token ${tokenFile} \
      --argjson hosts ${lib.escapeShellArg (builtins.toJSON declaredHosts)} '
        .desktopHosts = [$hosts[] | select(.url | IN($known[]) | not) | . + {clientToken: ($token | rtrimstr("\n"))}]
      '
  '';
}
