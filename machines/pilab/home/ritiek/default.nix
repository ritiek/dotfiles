{ config, pkgs, inputs, homelabMediaPath, everythingElsePath, enableLEDs, yubiluksEnvPath, ...}:
let
  everythingElseLuksUuid = "675a8b1f-68d0-4edb-add9-a9247ce1c997";

  verify-otp = pkgs.writeShellScriptBin "verify-otp" ''
    exec ${pkgs.python3.withPackages (ps: [ ps.pycryptodome ])}/bin/python3 \
      ${./scripts/verify-otp.py} "$@"
  '';

  homelab-mount = (pkgs.writeShellScriptBin "homelab-mount" ''
    set -x

    set +x
    # OTP path: derive LUKS passphrase from YubiKey OTP if HOMELAB_OTP is set
    if [ -n "$HOMELAB_OTP" ]; then
      if [ -z "$YUBIKEY_SECRET_KEY" ] && [ -f ${yubiluksEnvPath} ]; then
        set -a
        source ${yubiluksEnvPath}
        set +a
      fi
      export HOMELAB_OTP
      LUKS_PASSPHRASE=$(${verify-otp}/bin/verify-otp) || exit 1
    fi
    set -x

    # Mount HOMELAB_MEDIA partition only if not already mounted
    if ! mountpoint -q ${homelabMediaPath}; then
      if [ ! -e /dev/mapper/HOMELAB_MEDIA ]; then
        set +x
        if [ -n "$LUKS_PASSPHRASE" ]; then
          printf '%s' "$LUKS_PASSPHRASE" | cryptsetup open \
            --allow-discards \
            /dev/disk/by-label/HOMELAB_MEDIA \
            HOMELAB_MEDIA \
            --key-file=-
        else
          cryptsetup open \
            --allow-discards \
            /dev/disk/by-label/HOMELAB_MEDIA \
            HOMELAB_MEDIA
        fi
        set -x
      fi
      mount -o defaults,noatime,nodiscard,noautodefrag,ssd,space_cache=v2,compress-force=zstd:3 \
        /dev/mapper/HOMELAB_MEDIA \
        ${homelabMediaPath}
    fi

    # EVERYTHING_ELSE (nvme0n1p3) holds chocomelt's media stack, which mounts
    # it over NFS once it's exported below. By UUID: the USB drive it was
    # copied from carries the same LUKS label. A failure here must not stop
    # pilab's own services.
    if ! mountpoint -q ${everythingElsePath}; then
      if [ ! -e /dev/mapper/EVERYTHING_ELSE ]; then
        set +x
        if [ -n "$LUKS_PASSPHRASE" ]; then
          printf '%s' "$LUKS_PASSPHRASE" | cryptsetup open \
            --allow-discards \
            /dev/disk/by-uuid/${everythingElseLuksUuid} \
            EVERYTHING_ELSE \
            --key-file=-
        else
          cryptsetup open \
            --allow-discards \
            /dev/disk/by-uuid/${everythingElseLuksUuid} \
            EVERYTHING_ELSE
        fi
        set -x
      fi
      mount -o defaults,noatime,nodiscard,noautodefrag,ssd,space_cache=v2,compress-force=zstd:3,subvol=@EVERYTHING_ELSE \
        /dev/mapper/EVERYTHING_ELSE \
        ${everythingElsePath} \
        || echo "homelab-mount: couldn't mount EVERYTHING_ELSE"
    fi
    set +x
    unset LUKS_PASSPHRASE
    set -x

    # Readahead for the drives mounted above (pilab/default.nix).
    ${pkgs.systemd}/bin/systemd-tmpfiles --create --prefix=/sys/fs/btrfs

    # nfs-server isn't started at boot (hw-config.nix): start it now that both
    # drives are mounted (mp= exports), which also re-reads the exports
    # instead of waiting out nfsd's export cache.
    systemctl restart nfs-server.service

    # lsyncd copies the media stack's configs from EVERYTHING_ELSE onto
    # HOMELAB_MEDIA (services-paths.nix); it needs both mounted.
    systemctl restart lsyncd.service || echo "homelab-mount: lsyncd didn't start"

    ${pkgs.util-linux}/bin/runuser -u ${config.home.username} -- env XDG_RUNTIME_DIR=/run/user/$(id -u ${config.home.username}) ${pkgs.systemd}/bin/systemctl --user stop homelab-media-mount-monitor.service
  '');

  homelab-start = pkgs.writeShellScriptBin "homelab-start" ''
    set -x
    set +x
    source ${yubiluksEnvPath}
    set -x
    homelab-mount && (
      systemctl start autostart-vaultwarden.service
      systemctl start docker-backvault.service
      # systemctl start docker-dashy.service
      systemctl start autostart-homepage.service
      systemctl start docker-pihole.service
      systemctl start docker-uptime-kuma.service
      systemctl start docker-immich.service
      systemctl start autostart-tubearchivist.service
      systemctl start docker-paperless-ngx-webserver.service
      # systemctl start docker-filebrowser-quantum.service
      systemctl start autostart-copyparty.service
      systemctl start docker-forgejo.service
      # systemctl start docker-navidrome.service
      systemctl start autostart-navidrome.service
      systemctl start autostart-memos.service
      systemctl start docker-syncthing.service
      systemctl start docker-miniflux.service
      # systemctl start docker-gotify.service
      systemctl start docker-ntfy.service
      systemctl start docker-mosquitto.service
      systemctl start docker-frigate-notify.service
      # systemctl start docker-shiori.service
      systemctl start autostart-homebox.service
      systemctl start autostart-grocy.service
      # systemctl start docker-changedetection.service
      # systemctl start docker-frigate.service
      systemctl start autostart-habitica-server.service
      # systemctl start docker-ollama.service
      systemctl start autostart-open-webui.service
      systemctl start autostart-pwpush.service
      systemctl start docker-dawarich.service
      # systemctl start docker-rustdesk-hbbs.service
      # systemctl start docker-simplexchat-xftp-server.service docker-simplexchat-smp-server.service
      systemctl start autostart-nitter.service
      systemctl start autostart-mealie.service
      # systemctl start autostart-karakeep.service
      # systemctl start docker-karakeep.service
      systemctl start autostart-n8n.service
      # systemctl start docker-transmission.service
      systemctl start docker-glances.service
      systemctl start autostart-calibre-web-automated.service
      systemctl start autostart-calibre-web-automated-book-downloader.service
      systemctl start autostart-audiobookshelf.service
      systemctl start autostart-baikal.service
      systemctl start autostart-qdrant.service
      systemctl start autostart-scriberr.service
      systemctl start docker-atuin.service
      systemctl start autostart-searxng.service
      systemctl start autostart-invidious.service
      systemctl start autostart-redlib.service
      systemctl start docker-meshmonitor.service
      systemctl start autostart-manyfold.service
      systemctl start autostart-linkding.service
      systemctl start docker-open-archiver.service
      systemctl start docker-open-design.service
      systemctl start docker-meridian-proxy.service
      systemctl start docker-bifrost.service
      systemctl start autostart-ryot.service
      # systemctl start docker-audiomuse-ai-flask-app.service docker-audiomuse-ai-worker-instance.service
      systemctl start autostart-grampsweb.service
      systemctl start autostart-readeck.service
      systemctl start autostart-convertx.service
      # systemctl start docker-kopia.service

      machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user start spotdl-sync.timer
      machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user start paperless-ngx-sync.timer
      machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user start whatsapp-backup-verify-latest-snapshot.timer
      machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user start dns-resolution.timer
      # systemctl start spotdl-sync.timer

      # tailscale serve --bg --https=9445 127.0.0.1:9446
    )
  '';
in
{
  imports = [
    inputs.sops-nix.homeManagerModule

    ./gpio/bme680.nix
    ./services/ping-monitor.nix
    ./services/homelab-media-mount-monitor.nix
    ./services/spotdl.nix
    ./services/paperless-ngx.nix
    ./services/whatsapp-backup-verify.nix
    ./services/verify-sqlcipher-integrity.nix
    ./services/dns-resolution
    ./services/radicle.nix
    ./../../../../scripts/home/immich-env.nix
    ./../../../../scripts/home/tradingagents.nix
    ./../../../../modules/home/sops.nix
    ./../../../../modules/home/nix.nix
    ./../../../../modules/home/gnupg.nix
    ./../../../../modules/home/zsh
    ./../../../../modules/home/git
    ./../../../../modules/home/neovim
    # ./../../../../modules/home/zellij.nix
    ./../../../../modules/home/shpool.nix
    ./../../../../modules/home/btop.nix
    ./../../../../modules/home/ssh.nix
    ./../../../../modules/home/opencode
    ./../../../../modules/home/openchamber/server.nix
    ./../../../../modules/home/direnv.nix
    ./../../../../modules/home/rbw.nix
    ./../../../../modules/home/meshtastic.nix
  ];

  nixpkgs.config.allowUnfree = false;

  home = {
    stateVersion = "24.11";
    username = "ritiek";
    homeDirectory = "/home/ritiek";
    # file.home-nix = {
    #   source = ./.;
    #   target = "${config.home.homeDirectory}/.config/home-manager";
    # };
    packages = with pkgs; [
      any-nix-shell
      psmisc
      file
      moreutils
      lshw
      pciutils
      wget
      pv
      tio
      nix-output-monitor

      unzip
      unrar-wrapper
      sd
      compsize
      iotop
      python3Packages.ipython
      parted
      gdu

      python3
      docker-compose
      compose2nix

      iptables
      nmap
      dig
      cryptsetup
      btrfs-progs
      openssl
      deploy-rs

      miniserve
      bore-cli
      immich-cli
      restic
      discordchatexporter-cli
      slackdump
      sqlcipher
      httrack
      yt-dlp
      mosquitto
      iperf
      chafa
      wiremix

      libgpiod
      i2c-tools
      android-tools

      homelab-mount
      homelab-start
      verify-otp
      inputs.sops-shell.packages.${pkgs.stdenv.hostPlatform.system}.default

      (writeShellScriptBin "homelab-unmount" ''
        set -x

        # Unmount EVERY mountpoint backed by each encrypted device (deepest
        # path first), including bind mounts and any NFS-exported paths. A
        # bare "umount -l ${homelabMediaPath}" leaves those bind mounts
        # referencing the device, so "cryptsetup close" loops forever on
        # "Device or resource busy".
        #
        # nfsd pins both exports (TubeArchivist's videos and EVERYTHING_ELSE);
        # release them first. chocomelt's media stack waits on its hard NFS
        # mount until homelab-mount exports EVERYTHING_ELSE again. lsyncd
        # would stop with either drive anyway (BindsTo).
        systemctl stop nfs-server.service lsyncd.service

        for dev in HOMELAB_MEDIA EVERYTHING_ELSE; do
          mapper="/dev/mapper/$dev"
          [ -e "$mapper" ] || continue

          # Deepest-first so child bind mounts go before their parent.
          ${pkgs.util-linux}/bin/findmnt -rno TARGET --source "$mapper" 2>/dev/null \
            | ${pkgs.gawk}/bin/awk '{ print length, $0 }' \
            | ${pkgs.coreutils}/bin/sort -rn \
            | ${pkgs.coreutils}/bin/cut -d" " -f2- \
            | while read -r mp; do
                umount "$mp" 2>/dev/null || umount -l "$mp" 2>/dev/null || true
              done

          # Bounded retry in case a lazy unmount is still settling, instead of
          # letting cryptsetup spin on the device-mapper remove ioctl forever.
          for _ in 1 2 3 4 5 6 7 8 9 10; do
            cryptsetup close "$dev" && break
            sleep 1
          done
        done

        ${pkgs.util-linux}/bin/runuser -u ${config.home.username} -- env XDG_RUNTIME_DIR=/run/user/$(id -u ${config.home.username}) ${pkgs.systemd}/bin/systemctl --user start homelab-media-mount-monitor.service
      '')

      (writeShellScriptBin "homelab-stop" ''
        set -x
        systemctl stop autostart-vaultwarden.service docker-compose-vaultwarden-root.target
        systemctl stop docker-compose-backvault-root.target
        # systemctl stop docker-compose-dashy-root.target
        systemctl stop autostart-homepage.service docker-compose-homepage-root.target
        systemctl stop docker-compose-pihole-root.target
        systemctl stop docker-compose-uptime-kuma-root.target
        systemctl stop docker-compose-immich-root.target
        systemctl stop autostart-tubearchivist.service docker-compose-tubearchivist-root.target
        systemctl stop docker-compose-paperless-ngx-root.target
        # systemctl stop docker-compose-filebrowser-quantum-root.target
        systemctl stop autostart-copyparty.service docker-compose-copyparty-root.target
        systemctl stop docker-compose-forgejo-root.target
        systemctl stop autostart-navidrome.service docker-compose-navidrome-root.target
        systemctl stop autostart-memos.service docker-compose-memos-root.target
        systemctl stop docker-compose-syncthing-root.target
        systemctl stop docker-compose-miniflux-root.target
        # systemctl stop docker-compose-gotify-root.target
        systemctl stop docker-compose-frigate-notify-root.target docker-compose-mosquitto-root.target docker-compose-ntfy-root.target
        # systemctl stop docker-compose-shiori-root.target
        systemctl stop autostart-homebox.service docker-compose-homebox-root.target
        systemctl stop autostart-grocy.service docker-compose-grocy-root.target
        # systemctl stop docker-compose-changedetection-root.target
        # systemctl stop docker-compose-frigate-root.target
        systemctl stop autostart-habitica-server.service docker-compose-habitica-root.target
        systemctl stop autostart-open-webui.service docker-compose-ollama-webui-root.target
        systemctl stop autostart-pwpush.service docker-compose-pwpush-root.target
        systemctl stop docker-compose-dawarich-root.target
        systemctl stop docker-compose-rustdesk-root.target
        systemctl stop docker-compose-simplexchat-xftp-server-root.target docker-compose-simplexchat-smp-server-root.target
        systemctl stop autostart-nitter.service docker-compose-nitter-root.target
        systemctl stop autostart-mealie.service docker-compose-mealie-root.target
        # systemctl stop autostart-karakeep.service docker-compose-karakeep-root.target
        # systemctl stop docker-compose-karakeep-root.target
        systemctl stop autostart-n8n.service docker-compose-n8n-root.target
        # systemctl stop docker-compose-transmission-root.target
        systemctl stop docker-compose-qbittorrent-root.target
        systemctl stop autostart-jellyfin.service docker-compose-jellyfin-root.target
        systemctl stop docker-compose-radarr-root.target
        systemctl stop docker-compose-sonarr-root.target
        systemctl stop docker-compose-bazarr-root.target
        systemctl stop docker-compose-prowlarr-root.target
        systemctl stop docker-compose-jellyseerr-root.target
        systemctl stop docker-compose-glances-root.target
        systemctl stop autostart-calibre-web-automated.service docker-compose-calibre-web-automated-root.target
        systemctl stop autostart-calibre-web-automated-book-downloader.service docker-compose-calibre-web-automated-book-downloader-root.target
        systemctl stop autostart-audiobookshelf.service docker-compose-audiobookshelf-root.target
        systemctl stop autostart-baikal.service docker-compose-baikal-root.target
        systemctl stop autostart-qdrant.service docker-compose-qdrant-root.target
        systemctl stop autostart-scriberr.service docker-compose-scriberr-root.target
        systemctl stop docker-compose-atuin-root.target
        systemctl stop autostart-searxng.service docker-compose-searxng-root.target
        systemctl stop autostart-invidious.service docker-compose-invidious-root.target
        systemctl stop autostart-redlib.service docker-compose-redlib-root.target
        systemctl stop docker-compose-meshmonitor-root.target
        systemctl stop autostart-manyfold.service docker-compose-manyfold-root.target
        systemctl stop autostart-linkding.service docker-compose-linkding-root.target
        systemctl stop docker-compose-open-archiver-root.target
        systemctl stop docker-compose-meridian-root.target
        systemctl stop autostart-ryot.service docker-compose-ryot-root.target
        # systemctl stop docker-compose-audiomuse-root.target
        systemctl stop autostart-grampsweb.service docker-compose-grampsweb-root.target
        systemctl stop autostart-readeck.service docker-compose-readeck-root.target
        systemctl stop autostart-convertx.service docker-compose-convertx-root.target
        # systemctl stop docker-compose-kopia-root.target


        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop spotdl-sync.timer
        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop spotdl-sync.service
        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop paperless-ngx-sync.timer
        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop paperless-ngx-sync.service
        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop whatsapp-backup-verify-latest-snapshot.timer
        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop whatsapp-backup-verify-latest-snapshot.service
        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop dns-resolution.timer
        machinectl shell ${config.home.username}@ ${pkgs.systemd}/bin/systemctl --user stop dns-resolution.service
        # systemctl stop spotdl-sync.timer

        # tailscale serve --https=9445 off
      '')

    ];
  };
  programs = {
    command-not-found.enable = true;
    home-manager.enable = true;
    jq.enable = true;
    ripgrep.enable = true;
    fd.enable = true;
  };
}
