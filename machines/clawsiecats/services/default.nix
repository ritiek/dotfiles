{ config, lib, pkgs, inputs, ... }:

let
  primaryDomain = "clawsiecats.omg.lol";
  domains = [ primaryDomain ];
  # domains = [ primaryDomain "clawsiecats.lol" ];

  # Hardcoded prompt sent to hermes on a CI build failure. Edit here (not in
  # .github/workflows) to change what hermes is asked to do.
  matrixNotifyPrompt = "build failed. Please analyze the build log in the thread below, explain why it failed, and suggest possible solutions. Do NOT attempt to fix anything.";
  hermesUserId = "@hermes:pilab.lion-zebra.ts.net";

  # Receives a typed JSON payload from GitHub Actions (NOT a raw Matrix
  # message). Expected fields:
  #   { "job": "mishy", "run_url": "https://...", "pr_url": "https://..."|"", "log": "..." }
  # clawsiecats builds the full Matrix message (hardcoded prompt + @hermes
  # mention + HTML formatting) and sends the build log as a threaded reply.
  matrixNotifyScript = pkgs.writeShellScript "matrix-notify-script" ''
    set -euo pipefail
    HOMESERVER="http://radrubble.lion-zebra.ts.net:6168"
    USERNAME="github-actions"
    PASSWORD="$(cat /run/secrets/github_actions_matrix_user.password)"
    ROOM_ID="!hbc1delAaoyVn6To30BJ8gWvbkVUkR-P3r4ZJTlJT04"
    PROMPT="${matrixNotifyPrompt}"
    HERMES="${hermesUserId}"
    PAYLOAD="$1"

    JQ="${pkgs.jq}/bin/jq"
    CURL="${pkgs.curl}/bin/curl"
    DATE="${pkgs.coreutils}/bin/date"

    JOB="$(printf '%s' "$PAYLOAD" | "$JQ" -r '.job // "unknown"')"
    RUN_URL="$(printf '%s' "$PAYLOAD" | "$JQ" -r '.run_url // ""')"
    PR_URL="$(printf '%s' "$PAYLOAD" | "$JQ" -r '.pr_url // ""')"
    LOG="$(printf '%s' "$PAYLOAD" | "$JQ" -r '.log // "(no build log available)"')"

    # Plain-text and HTML bodies for the prompt message.
    PLAIN="$JOB $PROMPT"$'\n'"Run: $RUN_URL"
    HTML="<a href=\"https://matrix.to/#/$HERMES\">hermes</a>: $JOB $PROMPT<br>Run: <a href=\"$RUN_URL\">$RUN_URL</a>"
    if [ -n "$PR_URL" ]; then
      PLAIN="$PLAIN"$'\n'"PR: $PR_URL"
      HTML="$HTML<br>PR: <a href=\"$PR_URL\">$PR_URL</a>"
    fi

    MSG_JSON="$("$JQ" -n --arg p "$PLAIN" --arg h "$HTML" --arg u "$HERMES" \
      '{"msgtype":"m.text","format":"org.matrix.custom.html","body":$p,"formatted_body":$h,"m.mentions":{"user_ids":[$u]}}')"

    TOKEN="$("$CURL" -sf -X POST "$HOMESERVER/_matrix/client/v3/login" \
      -H "Content-Type: application/json" \
      -d "{\"type\":\"m.login.password\",\"identifier\":{\"type\":\"m.id.user\",\"user\":\"$USERNAME\"},\"password\":\"$PASSWORD\"}" \
      | "$JQ" -r '.access_token')"

    # First message: the prompt + mention. Capture its event_id for threading.
    TXN1="$("$DATE" +%s%N)"
    RESP="$("$CURL" -sf -X PUT \
      "$HOMESERVER/_matrix/client/v3/rooms/$ROOM_ID/send/m.room.message/$TXN1" \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      --data-binary "$MSG_JSON")"
    EVENT_ID="$(printf '%s' "$RESP" | "$JQ" -r '.event_id')"

    # Second message: the build log, as a threaded reply to the prompt.
    LOG_JSON="$("$JQ" -n --arg log "$LOG" --arg eid "$EVENT_ID" \
      '{"msgtype":"m.text","body":$log,"m.relates_to":{"rel_type":"m.thread","event_id":$eid,"is_falling_back":true,"m.in_reply_to":{"event_id":$eid}}}')"
    TXN2="$((TXN1 + 1))"
    "$CURL" -sf -X PUT \
      "$HOMESERVER/_matrix/client/v3/rooms/$ROOM_ID/send/m.room.message/$TXN2" \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      --data-binary "$LOG_JSON"

    "$CURL" -sf -X POST "$HOMESERVER/_matrix/client/v3/logout" \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "{}" >/dev/null 2>&1 || true
  '';

  # HTTP/3 for a TLS vhost. Every client here is ~220ms away, so the saved
  # round trip on connection setup and the absence of TCP head-of-line
  # blocking are both felt directly -- most visibly on Immich's web UI, which
  # fires a long tail of small thumbnail requests. The deployed nginx
  # (1.30.4) is built --with-http_v3_module, so no package change is needed.
  #
  # Requires UDP 443 in the firewall (opened below) and quic_bpf in the main
  # context (services.nginx.enableQuicBPF, set below) so that a client which
  # changes address still lands on the worker holding its connection state.
  #
  # Alt-Svc is what makes browsers try h3 at all; they only look for it on an
  # h1/h2 response. "always" so it is sent on error responses too.
  #
  # NOTE: this sits at server level, so it is inherited by every location --
  # but only for as long as no location declares an add_header of its own.
  # nginx drops *all* inherited add_headers the moment a level defines one.
  # If you add an add_header to a location here, repeat Alt-Svc there.
  #
  # Harmless on non-browser vhosts (attic, webhook, controlplane): Alt-Svc is
  # advisory and Go/Rust/CI clients ignore it. WebSockets have no h3
  # equivalent, but browsers fall back to h1/h2 for the Upgrade handshake, so
  # controlplane's proxyWebsockets keeps working.
  http3Vhost = {
    quic = true;
    http3 = true;
    extraConfig = ''
      add_header Alt-Svc 'h3=":443"; ma=86400' always;
    '';
  };

  mkVhosts = domain: {
    # No forceSSL/enableACME and no locations, so there is no TLS listener to
    # attach QUIC to. Left as-is deliberately.
    "jitsi.${domain}" = {
      basicAuthFile = config.sops.secrets."jitsi.htpasswd".path;
    };
    # "navidrome.${domain}" = http3Vhost // {
    #   forceSSL = true;
    #   enableACME = true;
    #   # Subsonic clients can send credentials in the query string.
    #   extraConfig = http3Vhost.extraConfig + ''
    #     access_log off;
    #   '';
    #   locations."/".extraConfig = ''
    #     set $upstream "pilab.lion-zebra.ts.net:4533";
    #     proxy_pass http://$upstream;
    #     proxy_http_version 1.1;
    #     proxy_set_header Host $host;
    #     proxy_set_header X-Real-IP $remote_addr;
    #     proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    #     proxy_set_header X-Forwarded-Proto $scheme;
    #     proxy_buffering off;
    #     proxy_read_timeout 300s;
    #   '';
    # };
    "immich.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;

      locations."/" = {
        # NOTE: recommendedProxySettings cannot be used here. The NixOS module
        # only emits it when the `proxyPass` *option* is set, and this location
        # writes proxy_pass by hand in extraConfig. It was previously set to
        # true and silently did nothing, so the forwarding headers below are
        # written out explicitly.
        extraConfig = ''
          set $upstream "pilab.lion-zebra.ts.net:2283";
          proxy_pass http://$upstream;

          # Keepalive/chunked-capable upstream. Without this nginx talks HTTP/1.0
          # upstream and has to buffer chunked request bodies to a temp file,
          # defeating proxy_request_buffering off below.
          proxy_http_version 1.1;

          # Immich recommended upload settings
          proxy_read_timeout 43200s;
          proxy_send_timeout 43200s;
          send_timeout 43200s;
          proxy_request_buffering off;
          client_body_buffer_size 1024k;

          # The timeouts above only cover the nginx<->upstream legs. This one
          # covers the browser->nginx body read, which otherwise stays at the
          # 60s default and kills slow uploads.
          client_body_timeout 43200s;

          # Stream responses straight through instead of spooling large
          # downloads to this VPS's disk (default cap is 1024m).
          proxy_max_temp_file_size 0;

          # Forwarding headers, normally supplied by recommendedProxySettings.
          # Without these Immich sees the tailnet upstream as the Host and has
          # no client IP or scheme at all.
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_set_header X-Forwarded-Host $host;

          # WebSocket support
          proxy_set_header Upgrade $http_upgrade;
          proxy_set_header Connection "upgrade";

          # Require App-Identity-Key header, checked against the secret *content*.
          # The check itself is rendered at activation time from a sops template
          # (see sops.templates."nginx-immich-gate" below): comparing against
          # config.sops.secrets.<name>.path here would compare against the
          # literal file path string instead of the secret, locking everyone out.
          # include ${config.sops.templates."nginx-immich-gate".path};
        '';
      };
    };
    "vaultwarden.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      # Keep the admin panel off the internet. ADMIN_TOKEN stays set, so the
      # panel is still reachable over the tailnet at
      # http://pilab.lion-zebra.ts.net:9446/admin -- vaultwarden takes the
      # session cookie's Secure flag from the request rather than from DOMAIN
      # and redirects to a relative path after login, so a plain-HTTP tailnet
      # origin works without a redirect loop.
      #
      # Everything else (/api, /identity, /notifications) has to stay open: no
      # Bitwarden client can send a custom header or basic auth, so any gate in
      # front of them breaks every client. Vaultwarden has no published
      # pre-auth vulnerability, so that trade is acceptable here.
      locations."^~ /admin".extraConfig = ''
        return 404;
      '';
      locations."/" = {
        recommendedProxySettings = true;
        extraConfig = ''
          set $upstream "pilab.lion-zebra.ts.net:9446";
          proxy_pass http://$upstream;
        '';
      };
    };
    "calibre.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      # calibre-web-automated mounts 19 routes with no auth decorator at all.
      # CVE-2026-7714 only names /cwa-convert-library-start and
      # /cwa-epub-fixer-start, but the whole cwa_functions.py surface is
      # unauthenticated: the /cwa-internal POST endpoints, the log archive
      # (info disclosure -- traversal itself is handled by secure_filename),
      # and the convert/fix job triggers, which anyone can use to kick off
      # library-wide work. v4.0.6 is the latest release and is what pilab
      # runs; upstream #1304 is open and the community fix was closed
      # unmerged, so block the prefixes at the edge instead of waiting.
      #
      # This also catches three routes that *are* login-gated
      # (cwa-convert-library/schedule, cwa-epub-fixer/schedule,
      # cwa-epub-fixer/run-book). That is deliberate -- maintenance belongs on
      # the tailnet at http://pilab.lion-zebra.ts.net:8083, same as
      # vaultwarden's admin panel.
      locations."~ ^/(cwa-internal|cwa-logs|cwa-convert-library|convert-library-|cwa-epub-fixer|epub-fixer-)".extraConfig = ''
        return 404;
      '';
      locations."/" = {
        recommendedProxySettings = true;
        extraConfig = ''
          set $upstream "pilab.lion-zebra.ts.net:8083";
          proxy_pass http://$upstream;
          proxy_buffer_size   1024k;
          proxy_buffers       4 512k;
          proxy_busy_buffers_size 1024k;

          # CWA reads its proxy-auth identity straight off the request and
          # ships none of upstream calibre-web's trusted-proxy or
          # shared-secret checks, so a client must never be able to supply it.
          # These two names are hardcoded in cps/usermanagement.py:224.
          #
          # The *username* header cannot be stripped here: its name comes from
          # config_reverse_proxy_login_header_name, which an admin sets at
          # runtime. So the control that actually matters is keeping
          # config_allow_reverse_proxy_header_login at 0 (it is). If that is
          # ever turned on, whatever header name gets configured has to be
          # stripped here too, or anyone can log in as any user.
          proxy_set_header Remote-Email "";
          proxy_set_header X-Remote-Email "";
        '';
      };
    };
    "controlplane.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:8088";
        proxyWebsockets = true;
        recommendedProxySettings = true;
      };
    };
    "headplane.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:3000";
        recommendedProxySettings = true;
      };
    };
    "search.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      basicAuthFile = config.sops.secrets."searx.htpasswd".path;
      locations."/" = {
        recommendedProxySettings = true;
        extraConfig = ''
          set $upstream "pilab.lion-zebra.ts.net:6040";
          proxy_pass http://$upstream;
          proxy_read_timeout 120s;
          proxy_connect_timeout 120s;
        '';
      };
    };
    "attic.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      locations."/" = {
        extraConfig = ''
          set $upstream "alcove.lion-zebra.ts.net:7080";
          proxy_pass http://$upstream;
          proxy_request_buffering off;
          proxy_max_temp_file_size 0;

          # Timeouts for large binary cache uploads (10 minutes)
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
          proxy_connect_timeout 600s;

          # Increase body size limit for large NAR files (0 = unlimited)
          client_max_body_size 0;

          # Use HTTP/1.1 for better connection handling
          proxy_http_version 1.1;

          # Limit download bandwidth to 4 MB/s
          limit_rate 4m;

          # Preserve headers needed by attic
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_set_header Connection "";
        '';
      };
      # Serve the attic-action cache at the domain root too, for substituter
      # consumers like nixbuild.net that reject URLs with a path.
      locations."~ ^/(nix-cache-info|[0-9a-z]+\\.narinfo|nar/.+)$".extraConfig = ''
        rewrite ^/(.*)$ /attic-action/$1 last;
      '';
    };
    "readeck.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      locations."/" = {
        recommendedProxySettings = true;
        extraConfig = ''
          set $upstream "pilab.lion-zebra.ts.net:2399";
          proxy_pass http://$upstream;
          proxy_set_header Host $host;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_buffer_size   1024k;
          proxy_buffers       4 512k;
          proxy_busy_buffers_size 1024k;
        '';
      };
    };
    "meridian.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      locations."/" = {
        recommendedProxySettings = true;
        extraConfig = ''
          include ${config.sops.templates."nginx-meridian-gate".path};
          set $upstream "pilab.lion-zebra.ts.net:3456";
          proxy_pass http://$upstream;
          proxy_http_version 1.1;

          # Claude turns stream and can run long; don't let nginx buffer or
          # time out a response mid-generation.
          proxy_buffering off;
          proxy_read_timeout 300s;
        '';
      };
    };
    # Bifrost (machines/pilab/compose/bifrost), the LLM gateway in front of
    # Meridian, ocfree and Nous. It authenticates both surfaces itself -- the
    # dashboard with the admin login, inference and /mcp with virtual keys --
    # so there is no nginx gate, unlike meridian above.
    "bifrost.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      locations."/" = {
        proxyWebsockets = true;
        extraConfig = ''
          set $upstream "pilab.lion-zebra.ts.net:3639";
          proxy_pass http://$upstream;

          # recommendedProxySettings is only emitted for the proxyPass option,
          # and the upstream has to stay a variable (see resolver above), so
          # write the forwarding headers out.
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_set_header X-Forwarded-Host $host;

          # Generations and the dashboard's live log stream idle between
          # chunks; don't buffer or time them out.
          proxy_buffering off;
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          # Long prompts and attached images.
          client_max_body_size 64m;
        '';
      };
    };
    # ocfree (./ocfree), the OpenCode free-tier middleman, as a public model provider.
    "models.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      # The only path open without the key: OpenCode reads it to register the
      # provider (`opencode auth login https://models.${domain}`). No secrets in it.
      locations."= /.well-known/opencode" = {
        recommendedProxySettings = true;
        proxyPass = "http://127.0.0.1:9997";
      };
      locations."/" = {
        # proxyPass (not a proxy_pass line) so recommendedProxySettings applies: ocfree
        # builds its public URLs from Host and X-Forwarded-Proto.
        proxyPass = "http://127.0.0.1:9997";
        recommendedProxySettings = true;
        extraConfig = ''
          include ${config.sops.templates."nginx-ocfree-gate".path};
          proxy_http_version 1.1;
          # Replies stream and a model can think for minutes between chunks.
          proxy_buffering off;
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          # Long prompts and attached images.
          client_max_body_size 64m;
        '';
      };
    };
    "webhook.${domain}" = http3Vhost // {
      forceSSL = true;
      enableACME = true;
      locations."~ ^/matrix/github-actions/new/" = {
        extraConfig = ''
          rewrite ^(.*)$ /hooks/matrix-notify break;
          proxy_pass http://127.0.0.1:9001;
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        '';
      };
    };
  };
  in
{
  imports = [
    inputs.simple-nixos-mailserver.nixosModules.default
    ./headscale
    ./ocfree
  ];

  sops.secrets = {
    "syncthing.gui_password" = {};
    "jitsi.htpasswd" = {
      owner = "nginx";
    };
    "syncplay.password" = {};
    "mail.me" = {};
    "searx.htpasswd" = {
      owner = "nginx";
    };
    "webhook_matrix.auth" = {};
    "github_actions_matrix_user.password" = {};
    "app_identity_header" = {};
    "meridian_api_key" = {};
  };

  # restartTriggers on the unit below only cover changes to the template *text*
  # (placeholders render to fixed markers at eval time), so rotating the bearer
  # token itself needs restartUnits here.
  sops.templates."matrix-notify-hooks" = {
    restartUnits = [ "matrix-notify-webhook.service" ];
    content = ''
      [
        {
          "id": "matrix-notify",
          "execute-command": "${matrixNotifyScript}",
          "command-working-directory": "/tmp",
          "http-methods": ["POST"],
          "pass-arguments-to-command": [{"source": "entire-payload", "name": "payload"}],
          "include-command-output-in-response": true,
          "trigger-rule": {
            "match": {
              "type": "value",
              "value": "Bearer ${config.sops.placeholder."webhook_matrix.auth"}",
              "parameter": {
                "source": "header",
                "name": "Authorization"
              }
            }
          }
        }
      ]
    '';
  };

  # Gate for the public immich vhosts: only requests carrying the
  # App-Identity-Key header with the secret value get proxied through,
  # everything else gets a 403. Included from the immich locations above.
  # restartUnits reloads nginx when the secret is rotated.
  sops.templates."nginx-immich-gate" = {
    owner = "nginx";
    restartUnits = [ "nginx.service" ];
    content = ''
      if ($http_app_identity_key != "${config.sops.placeholder."app_identity_header"}") {
        return 403;
      }
    '';
  };

  # Gate for the meridian vhost: only requests carrying the configured key as
  # either x-api-key or an Authorization: Bearer header (Meridian's own
  # MERIDIAN_API_KEY accepts both forms) get proxied through. nginx `if` has
  # no `or`, hence the two-step $meridian_authorized flag instead of a single
  # condition. restartUnits reloads nginx when the secret is rotated.
  sops.templates."nginx-meridian-gate" = {
    owner = "nginx";
    restartUnits = [ "nginx.service" ];
    content = ''
      set $meridian_authorized 0;
      if ($http_x_api_key = "${config.sops.placeholder."meridian_api_key"}") {
        set $meridian_authorized 1;
      }
      if ($http_authorization = "Bearer ${config.sops.placeholder."meridian_api_key"}") {
        set $meridian_authorized 1;
      }
      if ($meridian_authorized = 0) {
        return 403;
      }
    '';
  };

  environment.persistence."/nix/persist/system" = {
    directories = [
      "/var/lib/acme"
      "/var/lib/jitsi-meet"
      "/var/lib/prosody"
      "/var/lib/netbird"
      "/var/lib/netbird-birdnet"
      "/var/lib/netbird-mgmt"
      # {
      #     directory = "/var/lib/prosody";
      #     user = config.ids.uids.prosody;
      #     group = config.ids.gids.prosody;
      #     mode = "u=rwx,g=rx,o=";
      # }
      "/var/lib/syncthing"
      "/var/lib/vaultwarden-exports"
      # {
      #     directory = "/var/lib/syncthing";
      #     # user = config.ids.uids.syncthing;
      #     # group = config.ids.gids.syncthing;
      #     user = "syncthing";
      #     group = "syncthing";
      #     mode = "u=rwx,g=rx,o=";
      # }
    ];
    files = [ ];
  };

  nixpkgs.config.permittedInsecurePackages = [
    "jitsi-meet-1.0.9365"
  ];

  # systemd.tmpfiles.settings."10-syncthing" = {
  #   "/var/lib/syncthing".d = {
  #     mode = "0700";
  #     user = config.ids.uids.syncthing;
  #     group = config.ids.gids.syncthing;
  #   };
  # };

  # Both default to a 3GB Java heap, on a 2GB machine.
  systemd.services.jitsi-videobridge2.environment.VIDEOBRIDGE_MAX_MEMORY = "512m";
  systemd.services.jicofo.environment.JICOFO_MAX_MEMORY = "384m";

  services = {
    jitsi-meet = {
      enable = true;
      hostName = "jitsi.${primaryDomain}";
      config = {
        enableInsecureRoomNameWarning = true;
        fileRecordingsEnabled = false;
        liveStreamingEnabled = false;
        prejoinPageEnabled = true;
      };
      interfaceConfig = {
        SHOW_JITSI_WATERMARK = false;
        SHOW_WATERMARK_FOR_GUESTS = false;
      };
    };

    jitsi-videobridge.openFirewall = true;

    # The default logs every stanza at debug level.
    prosody.log = ''{ info = "*syslog" }'';

    # syncplay = {
    #   enable = true;
    #   passwordFile = config.sops.secrets."syncplay.password".path;
    #   useACMEHost = "syncplay.${primaryDomain}";
    # };

    # netbird = {
    #   enable = true;
    #   # useRoutingFeatures = "both";
    #   server = {
    #     enable = true;
    #     domain = "netbird.${primaryDomain}";
    #     enableNginx = false;
    #     management = {
    #       enable = true;
    #       domain = "management.netbird.${primaryDomain}";
    #       turnDomain = lib.mkForce "coturn.netbird.${primaryDomain}";
    #       turnPort = lib.mkForce 3478;
    #       enableNginx = false;
    #       oidcConfigEndpoint = "";
    #       settings = {
    #         EmbeddedIdP = {
    #           Enabled = true;
    #           DataDir = "/var/lib/netbird/idp";
    #           Issuer = "https://management.netbird.${primaryDomain}/oauth2";
    #           DashboardRedirectURIs = [
    #             "https://dashboard.netbird.${primaryDomain}/#callback"
    #             "https://dashboard.netbird.${primaryDomain}/silent-callback"
    #           ];
    #         };
    #         # TODO: For testing only. Re-generate and replace this key through SOPS.
    #         EncryptionKey = "***REMOVED***";
    #         # TODO: For testing only. Re-generate and replace this key through SOPS.
    #         DataStoreEncryptionKey = "***REMOVED***";
    #         Signal = {
    #           Proto = "https";
    #           URI = "signal.netbird.${primaryDomain}:443";
    #           Username = "";
    #           Password = null;
    #         };
    #         Stuns = [
    #           {
    #             Proto = "udp";
    #             URI = "stun:coturn.netbird.${primaryDomain}:3478";
    #             Username = "";
    #             Password = null;
    #           }
    #         ];
    #         TURNConfig = {
    #           CredentialsTTL = "12h";
    #           Secret = "not-secure-secret";
    #           TimeBasedCredentials = false;
    #           Turns = [
    #             {
    #               Proto = "udp";
    #               URI = "turn:coturn.netbird.${primaryDomain}:3478";
    #               Username = "netbird";
    #               Password = "netbird";
    #             }
    #           ];
    #         };
    #       };
    #     };
    #     signal = {
    #       enable = true;
    #       domain = "signal.netbird.${primaryDomain}";
    #       enableNginx = false;
    #     };
    #     dashboard = {
    #       enable = false;  # We're serving static files manually
    #       domain = "dashboard.netbird.${primaryDomain}";
    #       enableNginx = false;
    #       settings = {
    #         AUTH_AUTHORITY = "https://management.netbird.${primaryDomain}/oauth2";
    #         AUTH_CLIENT_ID = "netbird-dashboard";
    #         AUTH_AUDIENCE = "https://management.netbird.${primaryDomain}/oauth2";
    #         USE_AUTH0 = false;
    #       };
    #     };
    #     coturn = {
    #       enable = true;
    #       domain = "coturn.netbird.${primaryDomain}";
    #       useAcmeCertificates = true;
    #       password = "netbird";
    #     };
    #   };
    # };

    syncthing = {
      enable = true;
      openDefaultPorts = false;
      # openDefaultPorts = true;
      guiAddress = "127.0.0.1:8384";
      # guiAddress = "0.0.0.0:8384";
      user = "root";
      # group = "root";
      settings = {
        devices = {
          pilab = {
            id = "4ZGXF3T-AU3D6ZJ-JO4UQYO-O6TD5VT-KXB5XAA-BFMWMI7-Y7BFEFK-TUAIEA3";
            autoAcceptFolders = true;
          };
          # redmi-note-11 = {
          #   id = "DKK6FNQ-JCCB3XM-SD7G6RF-S22N4HW-OVRC35N-VICROEH-CMS6JCF-DY72SAJ";
          #   autoAcceptFolders = true;
          # };
          # keyberry = {
          #   id = "BK2AFLY-Z672PPH-HMKYCFW-HD6OQOZ-4TZWZDC-2IPGC6T-3Q6BCRZ-YL4KVQM";
          #   autoAcceptFolders = true;
          # };
        };
        folders = {
          # headscale = {
          #   enable = true;
          #   label = "Headscale Data";
          #   path = "/var/lib/headscale";
          #   devices = [
          #     "pilab"
          #   ];
          #   id = "u233w-44w2s";
          # };
          vaultwarden-exports = {
            enable = true;
            label = "Vaultwarden Exports";
            path = "/var/lib/vaultwarden-exports";
            devices = [
              "pilab"
              # "redmi-note-11"
              # "keyberry"
            ];
            id = "epeoa-hjrkf";
            type = "receiveonly";
          };
        };
      };
    };

    # uptime-kuma = {
    #   enable = true;
    #   # appriseSupport = false;
    #   appriseSupport = true;
    #   settings = {
    #     # HOST = "0.0.0.0";
    #     HOST = "127.0.0.1";
    #     PORT = "3001";
    #     # FIXME: This results in a permission error during nixos-rebuild.
    #     # DATA_DIR = lib.mkForce "/root/uptime-kuma";
    #   };
    # };

    nginx = {
      enable = true;
      clientMaxBodySize = "0";
      # Route QUIC packets to the right worker by Connection ID instead of by
      # 4-tuple hash. Without this, a client that changes address (wifi ->
      # cellular) migrates its QUIC connection but its packets then hash to a
      # worker holding no state for it, so migration silently fails on any
      # multi-worker nginx. The immich vhost already sets quic/http3, so this
      # is what makes that actually usable. Linux 5.7+ only.
      enableQuicBPF = true;
      # Use systemd-resolved's stub as the nginx resolver so that .ts.net
      # upstream hostnames (resolved via Tailscale MagicDNS) are looked up at
      # request time rather than at nginx startup. Combined with variable-based
      # proxy_pass below, this prevents nginx from failing to start on boot
      # before Tailscale is connected. 127.0.0.53 is always available since
      # systemd-resolved starts independently of Tailscale.
      # gixy cannot access sops runtime secrets during nix build phase
      validateConfigFile = false;
      resolver.addresses = [ "127.0.0.53" ];
      eventsConfig = ''
        worker_connections 10240;
      '';
      commonHttpConfig = ''
      '';
      # Extra vhosts go inside mkMerge's list: `mkMerge [...] // { ... }` merges
      # them into the mkMerge wrapper itself, where they are silently ignored.
      virtualHosts = lib.mkMerge (map mkVhosts domains ++ [ {
        # "miniserve.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   # locations."/".root = pkgs.miniserve;
        #   locations."/".proxyPass = "http://100.64.0.5:7055";
        # };
        # "puwush.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:5100";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # "trmnl.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #     extraConfig = ''
        #       set $upstream "pilab.lion-zebra.ts.net:8093";
        #       proxy_pass http://$upstream;
        #     '';
        #   };
        # };

        # # Netbird dashboard - serve static files with injected config
        # "dashboard.netbird.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   root = pkgs.runCommand "netbird-dashboard-configured" {
        #     nativeBuildInputs = [ pkgs.gettext ];
        #     USE_AUTH0 = "false";
        #     AUTH_AUTHORITY = "https://management.netbird.${primaryDomain}/oauth2";
        #     AUTH_CLIENT_ID = "netbird-dashboard";
        #     AUTH_CLIENT_SECRET = "";
        #     AUTH_SUPPORTED_SCOPES = "openid profile email offline_access";
        #     AUTH_AUDIENCE = "https://management.netbird.${primaryDomain}/oauth2";
        #     NETBIRD_MGMT_API_ENDPOINT = "https://netbird.${primaryDomain}";
        #     NETBIRD_MGMT_GRPC_API_ENDPOINT = "https://netbird.${primaryDomain}";
        #     AUTH_REDIRECT_URI = "";
        #     AUTH_SILENT_REDIRECT_URI = "";
        #     NETBIRD_TOKEN_SOURCE = "accessToken";
        #     NETBIRD_DRAG_QUERY_PARAMS = "";
        #     NETBIRD_HOTJAR_TRACK_ID = "";
        #     NETBIRD_GOOGLE_ANALYTICS_ID = "";
        #     NETBIRD_GOOGLE_TAG_MANAGER_ID = "";
        #     NETBIRD_WASM_PATH = "";
        #   } ''
        #     cp -r ${pkgs.netbird-dashboard} $out
        #     chmod -R +w $out
        #     # Replace only our specific $VARIABLE placeholders, not arbitrary $ in JS
        #     for f in $(find $out -type f \( -name "*.js" -o -name "*.html" \)); do
        #       envsubst '$USE_AUTH0 $AUTH_AUTHORITY $AUTH_CLIENT_ID $AUTH_CLIENT_SECRET $AUTH_SUPPORTED_SCOPES $AUTH_AUDIENCE $NETBIRD_MGMT_API_ENDPOINT $NETBIRD_MGMT_GRPC_API_ENDPOINT $AUTH_REDIRECT_URI $AUTH_SILENT_REDIRECT_URI $NETBIRD_TOKEN_SOURCE $NETBIRD_DRAG_QUERY_PARAMS $NETBIRD_HOTJAR_TRACK_ID $NETBIRD_GOOGLE_ANALYTICS_ID $NETBIRD_GOOGLE_TAG_MANAGER_ID $NETBIRD_WASM_PATH' < "$f" > "$f.tmp" && mv "$f.tmp" "$f"
        #     done
        #   '';
        #   extraConfig = ''
        #     # Strip trailing slash internally, then try .html variant for Next.js static export
        #     location ~ ^(.+)/$ {
        #       try_files $uri $1.html /index.html;
        #     }
        #     location / {
        #       try_files $uri $uri.html /index.html;
        #     }
        #   '';
        # };
        # # Netbird management API
        # "management.netbird.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   http2 = true;
        #   extraConfig = ''
        #     location /signalexchange.SignalExchange {
        #       grpc_pass grpc://127.0.0.1:10000;
        #       grpc_set_header Host $host;
        #       grpc_set_header X-Real-IP $remote_addr;
        #       grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       grpc_read_timeout 3600s;
        #       grpc_send_timeout 3600s;
        #     }
        #     location / {
        #       grpc_pass grpc://127.0.0.1:33073;
        #       grpc_set_header Host $host;
        #       grpc_set_header X-Real-IP $remote_addr;
        #       grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       grpc_read_timeout 3600s;
        #       grpc_send_timeout 3600s;
        #     }
        #     location /api {
        #       proxy_pass http://127.0.0.1:8011;
        #       proxy_set_header Host $host;
        #       proxy_set_header X-Real-IP $remote_addr;
        #       proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       proxy_set_header X-Forwarded-Proto $scheme;
        #     }
        #     location /oauth2 {
        #       proxy_pass http://127.0.0.1:8011;
        #       proxy_set_header Host $host;
        #       proxy_set_header X-Real-IP $remote_addr;
        #       proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       proxy_set_header X-Forwarded-Proto $scheme;
        #     }
        #   '';
        # };
        # # Netbird API / management gRPC endpoint
        # "netbird.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   http2 = true;
        #   extraConfig = ''
        #     location /signalexchange.SignalExchange {
        #       grpc_pass grpc://127.0.0.1:10000;
        #       grpc_set_header Host $host;
        #       grpc_set_header X-Real-IP $remote_addr;
        #       grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       grpc_read_timeout 3600s;
        #       grpc_send_timeout 3600s;
        #     }
        #     location / {
        #       grpc_pass grpc://127.0.0.1:33073;
        #       grpc_set_header Host $host;
        #       grpc_set_header X-Real-IP $remote_addr;
        #       grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       grpc_read_timeout 3600s;
        #       grpc_send_timeout 3600s;
        #     }
        #     location /api {
        #       proxy_pass http://127.0.0.1:8011;
        #       proxy_set_header Host $host;
        #       proxy_set_header X-Real-IP $remote_addr;
        #       proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       proxy_set_header X-Forwarded-Proto $scheme;
        #     }
        #   '';
        # };
        # # Netbird signal server
        # "signal.netbird.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   http2 = true;
        #   extraConfig = ''
        #     location / {
        #       grpc_pass grpc://127.0.0.1:10000;
        #       grpc_set_header Host $host;
        #       grpc_set_header X-Real-IP $remote_addr;
        #       grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #       grpc_read_timeout 3600s;
        #       grpc_send_timeout 3600s;
        #     }
        #   '';
        # };

        # "nitter.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:5095";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # "ollama.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:3020";
        #     proxyWebsockets = true;
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # "ha.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:8123";
        #     proxyWebsockets = true;
        #     recommendedProxySettings = true;
        #   };
        # };
        # "paperless.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:8010";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # n8n on pilab. Before enabling, set these in pilab's
        # compose/n8n/stack.env so n8n builds correct webhook/editor URLs and
        # trusts X-Forwarded-For from this hop:
        #   WEBHOOK_URL=https://n8n.clawsiecats.omg.lol/
        #   N8N_EDITOR_BASE_URL=https://n8n.clawsiecats.omg.lol/
        #   N8N_PROXY_HOPS=1
        # "n8n.${primaryDomain}" = http3Vhost // {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/".extraConfig = ''
        #     set $upstream "pilab.lion-zebra.ts.net:5678";
        #     proxy_pass http://$upstream;
        #     proxy_http_version 1.1;
        #     proxy_set_header Host $host;
        #     proxy_set_header X-Real-IP $remote_addr;
        #     proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #     proxy_set_header X-Forwarded-Proto $scheme;
        #     # Editor UI push channel (/rest/push) is a WebSocket.
        #     proxy_set_header Upgrade $http_upgrade;
        #     proxy_set_header Connection "upgrade";
        #     # Execution/webhook responses can stream and run long.
        #     proxy_buffering off;
        #     proxy_read_timeout 300s;
        #   '';
        # };
        # "git.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:3033";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # "filebrowser.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:8188";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # "habitica.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://pilab.lion-zebra.ts.net:3000";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # "uptime-kuma.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://127.0.0.1:3001";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
        # "prefect.${primaryDomain}" = {
        #   forceSSL = true;
        #   enableACME = true;
        #   locations."/" = {
        #     proxyPass = "http://100.117.162.60:4200";
        #     # Need this enabled to avoid header request issues.
        #     recommendedProxySettings = true;
        #   };
        # };
      } ]);
      streamConfig = ''
        resolver 127.0.0.53;
        server {
          listen 0.0.0.0:5219;
          proxy_timeout 20s;
          set $upstream "pilab.lion-zebra.ts.net:5219";
          proxy_pass $upstream;
        }
        server {
          listen 0.0.0.0:5220;
          proxy_timeout 20s;
          set $upstream "pilab.lion-zebra.ts.net:5220";
          proxy_pass $upstream;
        }
        server {
          listen 0.0.0.0:8776;
          proxy_timeout 600s;
          set $upstream "pilab.lion-zebra.ts.net:8776";
          proxy_pass $upstream;
        }
        # 3proxy on pilab and keyberry, exiting from their public IPs
        # server {
        #   listen 0.0.0.0:8091;
        #   proxy_timeout 600s;
        #   set $upstream "pilab.lion-zebra.ts.net:8090";
        #   proxy_pass $upstream;
        # }
        # server {
        #   listen 0.0.0.0:8092;
        #   proxy_timeout 600s;
        #   set $upstream "keyberry.lion-zebra.ts.net:8090";
        #   proxy_pass $upstream;
        # }
      '';
    };
  };

  systemd.services.matrix-notify-webhook = {
    description = "Matrix notification webhook";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" "sops-nix.service" ];
    # The hooks file path is a stable sops-template path, so the unit definition
    # never changes across rebuilds even when the script content does. webhook
    # only reads its hooks (and the baked execute-command path) at startup, so we
    # must force a restart whenever the script or hooks template content changes.
    restartTriggers = [
      matrixNotifyScript
      config.sops.templates."matrix-notify-hooks".content
    ];
    serviceConfig = {
      ExecStart =
        let hooksFile = config.sops.templates."matrix-notify-hooks".path;
        in "${pkgs.webhook}/bin/webhook -hooks ${hooksFile} -ip 127.0.0.1 -port 9001";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };

  mailserver = {
    enable = false;
    stateVersion = 3;
    fqdn = "mail.${primaryDomain}";
    domains = [ primaryDomain ];

    accounts = {
      "me@${primaryDomain}" = {
        hashedPasswordFile = config.sops.secrets."mail.me".path;
        # aliases = [ "" ];
      };
    };

    # certificateScheme = "acme-nginx";
  };
  
  security.acme = {
    acceptTerms = true;
    defaults.email = "ritiekmalhotra123@gmail.com";
    certs."syncplay.${primaryDomain}".webroot = "/var/lib/acme/acme-challenge";
    certs."coturn.netbird.${primaryDomain}".webroot = "/var/lib/acme/acme-challenge";
  };

  networking.firewall = {
    allowedTCPPorts = [
      # 3proxy HTTP proxy, plus forwards to pilab and keyberry's 3proxy
      # 8090
      # 8091
      # 8092

      # NGINX and ACME
      80
      443

      # Bore tunnels
      7835
      4200

      # Bombsquad
      43210

      5219
      5220

      8776  # Radicle

      # Coturn TURN/STUN
      3478
      3479
      5349
      5350
    ];
    allowedUDPPorts = [
      # HTTP/3 (QUIC) for the immich vhost
      443

      # Bombsquad
      43210

      # DERP STUN
      3478
      41641

      # Coturn TURN/STUN
      3479
      5349
      5350
    ];
    # extraCommands = ''
    #   # Commenting these out for now as these rules interfere with running
    #   # Bombsquad server natively on the machine.
    #   ${pkgs.iptables}/bin/iptables -A FORWARD -i %i -j ACCEPT
    #   # Reverse proxy a bombsquad server running behind a NAT via Tailscale.
    #   ${pkgs.iptables}/bin/iptables -t nat -A POSTROUTING -o tailscale0 -j MASQUERADE
    #   ${pkgs.iptables}/bin/iptables -t nat -A PREROUTING -p udp --dport 43210 -j DNAT --to-destination 100.104.56.111:43210
    # '';
  };
}
