{ lib, pkgs, inputs, config, osConfig, hostName, ... }:

let
  cactus = pkgs.fetchurl {
    url = "https://immich.clawsiecats.omg.lol/api/assets/75f7fcc0-0465-42d6-8166-d98e5740bc2f/original?slug=cactus";
    sha256 = "sha256-WeZxd4Ic4OdFHTCZO8UdMGXg/2GNTya28JdVa3+gvQQ=";
  };
  sunrise = pkgs.fetchurl {
    url = "https://immich.clawsiecats.omg.lol/api/assets/f7c51f4f-16b5-4e94-951b-bb2286059e7d/original?slug=sunrise";
    sha256 = "sha256-5MVdhQSPWTAGwa990Edqjyh4HcwfuPlQ67KvrDh6eew=";
  };
  sakura = pkgs.fetchurl {
    url = "https://immich.clawsiecats.omg.lol/api/assets/07d2afcd-335c-4a0e-a0cf-ee53a0118bc1/original?slug=sakura";
    sha256 = "sha256-get3dCQed94LTx8sByjU5fj45iotaPrHmfvV8AMzRgo=";
  };

  # Persistent headed Chromium exposing CDP on 127.0.0.1:9222, launched
  # on deskette only. Every other machine's OpenCode playwright MCP attaches
  # to this shared browser over Tailscale via chromium-cdp-forward (socat).
  # Wrapped in a restart loop (niri's spawn-sh-at-startup has no process
  # supervision, so the loop IS the supervision).
  chromium-cdp-launcher = pkgs.writeShellScriptBin "chromium-cdp-launcher" ''
    export LIBVA_DRIVER_NAME=i965
    while true; do
      ${pkgs.chromium}/bin/chromium \
        --ozone-platform=wayland \
        --remote-debugging-port=9222 \
        --remote-allow-origins=* \
        --user-data-dir="${config.home.homeDirectory}/.config/chromium" \
        --no-first-run \
        --password-store=basic
      sleep 2
    done
  '';

  # Desktop client for pilab's ntfy server. `ntfy subscribe` runs
  # ntfy-notify once per message (fields come in as NTFY_* env vars).
  # Per-service icons, <service>.png, pinned from homarr-labs/dashboard-icons.
  ntfy-icons = pkgs.linkFarm "ntfy-icons" (lib.mapAttrsToList (name: hash: {
    name = "${name}.png";
    path = pkgs.fetchurl {
      url = "https://raw.githubusercontent.com/homarr-labs/dashboard-icons/d3b9234dd56f3af5862f06741f0dce101193b3df/png/${name}.png";
      inherit hash;
    };
  }) {
    frigate = "sha256-h2Qs+wPZAqvZDC+XnjZU5Aa0qXJeT2uPcc4zORzlw9s=";
    qbittorrent = "sha256-PQOiyRRAqFq2h5IH+Q4XqP+clYCuWibsOmSywkGPcBk=";
    gatus = "sha256-ExDhrhereHDotI9PjDtfEATqwlMk4GD0aDg6d2MlEGY=";
    uptime-kuma = "sha256-TunsQnTgLWMJLdtx2i5xyVCr5A3GvoqIBCtWZGTAtww=";
    radarr = "sha256-LRU0+HUT4qejtpllTf7SunD29laT7UoBXklzFRNeLmc=";
    sonarr = "sha256-ptMoPQIytaC9BXLz0m7cvmTQfTb0PD/CjU8LwVXq9Jo=";
    prowlarr = "sha256-cPzVvWQr/mWTbkdGlJfeY4773rjTDqkW/ff5x0PX6Qg=";
    bazarr = "sha256-UnzDBbVWV+odsX3p2WK+ZhGgmz8ZcrEltoo+s7FSnkU=";
    jellyfin = "sha256-LkXHuwSx/bxwc3vhZ2xzvPvpjc2fctzQYxlscHXGWzc=";
    seerr = "sha256-pjGSKgB6EEz3kSBpH1mbVoYvKF3XZbqwt0TaAHmnBcw=";
    changedetection = "sha256-EjJROboeUjDSQwLlSRKqivFfVdxpJ8gry/iqvkiePBc=";
    ntfy = "sha256-eHqBHmPXPz7tJGfsMG4WlER4zsrmL2vIovP2V3S9vJg=";
  });
  ntfy-notify = pkgs.writeShellScript "ntfy-notify" ''
    PATH=${lib.makeBinPath [ pkgs.jq pkgs.curl pkgs.libnotify pkgs.xdg-utils pkgs.coreutils ]}
    click=$(jq -r '.click // empty' <<<"$NTFY_RAW")
    image=$(jq -r '.attachment.url // empty' <<<"$NTFY_RAW")
    # The topic names the service, except the shared "arr" topic, where the
    # title starts with the app name ("Sonarr - Episode Grabbed").
    service=$NTFY_TOPIC
    if [ "$service" = arr ]; then
      service=''${NTFY_TITLE%% *}
      service=''${service,,}
    fi
    icon=${ntfy-icons}/$service.png
    [ -f "$icon" ] || icon=${ntfy-icons}/ntfy.png
    # Backgrounded so a notification waiting on its "Open" action doesn't
    # block the next message.
    (
      snap=
      if [ -n "$image" ]; then
        snap=$(mktemp --suffix=.jpg)
        curl -sf -o "$snap" "$image" || { rm -f "$snap"; snap=; }
      fi
      urgency=normal
      [ "''${NTFY_PRIORITY:-3}" -ge 4 ] && urgency=critical
      action=$(notify-send -a "$service" -u "$urgency" -i "$icon" \
        ''${snap:+-h "string:image-path:$snap"} ''${click:+-A open=Open} \
        "''${NTFY_TITLE:-$NTFY_TOPIC}" "$NTFY_MESSAGE")
      [ "$action" = open ] && xdg-open "$click"
      [ -n "$snap" ] && rm -f "$snap"
    ) </dev/null >/dev/null 2>&1 &
  '';
  # mishy and airbook run the Noctalia shell, which replaces waybar, swaync, swayosd,
  # hyprpaper, hypridle/hyprlock, gammastep and the lxqt polkit agent.
  noctalia = builtins.elem hostName [ "mishy" "airbook" ];
  nvidia = osConfig.hardware.nvidia.enabled or false;
  noctalia-config = (pkgs.formats.toml { }).generate "noctalia-config.toml" {
    shell.polkit_agent = true;
    # Colours generated from the wallpaper: purple with the sunrise one.
    theme = {
      mode = "dark";
      source = "wallpaper";
      wallpaper_scheme = "m3-content";
    };
    # Keep the shell off the ScreenPad (HDMI-A-2); toasts/OSD only take an allowlist.
    notification = { layer = "overlay"; monitors = [ "eDP-1" "HDMI-A-1" ]; };
    osd.monitors = [ "eDP-1" "HDMI-A-1" ];
    bar.default = {
      monitor."HDMI-A-2".enabled = false;
      widget_spacing = 10; # default 6
      # Now-playing in the center; clock between brightness and battery.
      # Lists replace Noctalia's defaults wholesale, so the full right side is restated.
      center = [ "media" ];
      end = [ "tray" "notifications" "clipboard" "network" "bluetooth"
              "volume" "brightness" "clock" "battery" "control-center" "session" ];
    };
    # Now-playing text width in px (default 220). 525 is the most that fits beside the
    # right-side icons on eDP-1 (1920 wide) without overlapping them.
    widget.media.max_length = 525;
    # Show workspace names (set with Mod+N); unnamed ones keep their number.
    widget.workspaces = { label_source = "name"; max_label_chars = 12; };
    # Same fixed 4300K that gammastep applied.
    nightlight = {
      enabled = true;
      force = true;
      temperature_night = 4300;
    };
    # Same timeouts hypridle used; lock-before-suspend is on by default.
    idle.behavior = {
      lock = { enabled = true; action = "lock"; timeout = 1800; };
      screen-off = { enabled = true; action = "screen_off"; timeout = 3600; };
    };
    wallpaper = {
      fill_mode = "crop";
      default.path = builtins.toString sunrise;
      monitors = {
        "HDMI-A-1".path = builtins.toString sakura;
        "DP-1".path = builtins.toString sakura; # airbook's USB-C monitor
        "HDMI-A-2".path = builtins.toString cactus;
      };
    };
  };

  # Rename the focused workspace; an empty name clears it, Escape cancels.
  rename-workspace = pkgs.writeShellScript "rename-workspace" ''
    name=$(rofi -dmenu -p "Workspace name" -l 0 </dev/null) || exit 0
    if [ -n "$name" ]; then
      niri msg action set-workspace-name "$name"
    else
      niri msg action unset-workspace-name
    fi
  '';

  ntfy-desktop = pkgs.writeShellScript "ntfy-desktop" ''
    while true; do
      ${pkgs.ntfy-sh}/bin/ntfy subscribe \
        -k "$(cat ${config.sops.secrets."ntfy.token".path})" \
        http://pilab.lion-zebra.ts.net:8894/frigate,qbittorrent,gatus,uptime-kuma,arr,jellyfin,seerr,changedetection \
        ${ntfy-notify}
      sleep 10
    done
  '';

  # Dictation key: toggles hex. If hex isn't ready it is started and its speech model
  # downloaded, with the progress in a notification. "start" does only that, for login.
  hex-dictation = pkgs.writeShellScript "hex-dictation" ''
    PATH=${lib.makeBinPath [ pkgs.unstable.anomaly-hex pkgs.jq pkgs.libnotify pkgs.util-linux pkgs.coreutils ]}:$PATH
    if [ "$1" != start ] && hex dictation toggle; then exit; fi

    # One at a time: while another runs, its notification is already on screen.
    exec 9>"$XDG_RUNTIME_DIR/hex-dictation.lock"
    flock -n 9 || exit 0
    hex status >/dev/null || niri msg action spawn -- hex service

    # Noctalia tells only the last sender that a notification was dismissed, so each update
    # waits on it and replaces the previous one. A press after dismissing shows it again.
    id=0 waiter=
    notify() {
      if [ -n "$waiter" ]; then kill "$waiter" 2>/dev/null || exit 0; fi
      exec 8< <(exec notify-send -a Hex -p --wait -r "$id" -t "$1" Dictation "$2" 9>&-)
      waiter=$!
      read -r id <&8
    }

    asked= total=
    for ((i = 0; ; i++)); do
      read -r state detail < <(hex status --json | jq -r '.model |
        if .preparing then "downloading \(.downloaded_bytes / 1000000 | floor)"
        elif .installed then "ready"
        else "missing \(.error // "")" end')
      case $state in
        ready) break ;;
        downloading)
          [ -n "$total" ] || total=$(hex model list --json | jq '.models[] | select(.selected).size
            | split(" ") | (.[0] | tonumber) * (if .[1] == "GB" then 1000 else 1 end) | floor')
          notify 0 "Downloading the speech model: $((100 * detail / total))% ($detail of $total MB)" ;;
        missing)
          # hex starts this download itself on its first run, and asking again would cancel it.
          if [ -n "$asked" ]; then
            notify 10000 "Couldn't download the speech model. Press the key to try again. $detail"
            exit 1
          elif [ -n "$detail" ] || [ "$i" -ge 8 ]; then
            hex model install && asked=1
          fi ;;
        *)
          if [ "$i" -ge 30 ]; then
            notify 10000 "Hex didn't start."
            exit 1
          fi ;;
      esac
      sleep 1
    done

    if [ "$1" = start ] && [ -z "$waiter" ]; then exit; fi
    for _ in {1..15}; do
      status=$(hex status --json | jq -r .listener.status)
      [ "$status" = Enabled ] && break
      sleep 1
    done
    [ "$status" = Enabled ] && status="Ready. Press the key again to dictate."
    notify 5000 "$status"
  '';
in
{
  imports = [
    ./../../../scripts/home/swaync-focus-window.nix
  ];

  sops.secrets."ntfy.token" = {};

  home.packages = with pkgs; [
    niri
    hyprpicker    # Color picker
    # hyprshot      # Screenshot tool
    # hyprcursor    # Cursor theme tool

    xdg-desktop-portal-hyprland
    # wl-clipboard  # Already provided by wl-clipboard-rs in main config
    grim
    slurp
    wdisplays
    wlopm
    xwayland-satellite
    rose-pine-cursor
  ] ++ (if noctalia then [
    pkgs.noctalia
    # From unstable, as nixpkgs-wayland's overlay makes ours miss the binary cache.
    pkgs.unstable.anomaly-hex
  ] else [
    # Use Hyprland ecosystem tools instead of Sway equivalents
    hyprpaper     # Instead of swaybg
    hypridle      # Instead of swayidle

    # Fixed color temperature:
    # 1. hyprsunset doesn't work on NixOS
    # 2. had trouble with wlsunset to maintain constant temp recently
    gammastep
  ]) ++ lib.optionals nvidia [
    # Wrapper to disable NVIDIA offload (use Intel GPU instead)
    # for screenshare to work.
    (pkgs.writeShellScriptBin "nvidia-unoffload" ''
      export __NV_PRIME_RENDER_OFFLOAD=0
      exec "$@"
    '')
  ] ++ lib.optionals (!noctalia) (if nvidia then [
    # Wrapper to automatically run hyprlock without NVIDIA offload
    (pkgs.writeShellScriptBin "hyprlock" ''
      exec nvidia-unoffload "${pkgs.hyprlock}/bin/hyprlock" "$@"
    '')

    # Wrapper to automatically run swayosd-server without NVIDIA offload
    (pkgs.writeShellScriptBin "swayosd-server" ''
      exec nvidia-unoffload "${pkgs.swayosd}/bin/swayosd-server" "$@"
    '')

    # Wrapper to automatically run swayosd-client without NVIDIA offload
    (pkgs.writeShellScriptBin "swayosd-client" ''
      exec nvidia-unoffload "${pkgs.swayosd}/bin/swayosd-client" "$@"
    '')
  ] else [
    hyprlock
  ]);

  xdg.configFile."noctalia/config.toml" = lib.mkIf noctalia { source = noctalia-config; };

  # Close what niri started when logging out. Otherwise tray and background programs
  # (tailscale systray, ntfy) outlive the session and the next login adds a second copy.
  xdg.configFile."systemd/user/app-niri-.scope.d/logout.conf".text = ''
    [Unit]
    PartOf=graphical-session.target
  '';

  # xdph (the ScreenCast backend here) hides the pointer unless asked, and
  # Chromium never asks for a mode. 2 = embed the cursor in the captured frames.
  xdg.configFile."hypr/xdph.conf".text = ''
    screencopy {
        cursor_mode = 2
    }
  '';

  xdg.configFile."niri/config.kdl".text = ''
// Niri configuration equivalent to Hyprland setup

input {
    keyboard {
        xkb {
            layout "us"
        }
        repeat-delay 600
        repeat-rate 25
    }
    
    touchpad {
        tap
        dwt
        natural-scroll
        accel-speed ${if hostName == "airbook" then "0.3" else "0.2"}
        accel-profile "${if hostName == "airbook" then "flat" else "adaptive"}"
        tap-button-map "left-right-middle"
        scroll-method "two-finger"
        click-method "button-areas"
        scroll-factor 0.2
    }
    
    mouse {
        accel-speed 0.0
        accel-profile "flat"
    }

    tablet {
        map-to-output "eDP-1"
    }

    touch {
        map-to-output "eDP-1"
    }

    focus-follows-mouse max-scroll-amount="0%"
    // workspace-auto-back-and-forth
}

${if hostName == "mishy" then ''
output "eDP-1" {
    mode "1920x1080@60"
    position x=0 y=0
    scale 1.0
    transform "normal"
    variable-refresh-rate on-demand=true
    focus-at-startup
    // hot-corners {
    //     top-left "none"
    // }
    // hot-corners {
    //     off
    // }
    // backdrop-color "#FF0000"
    // hot-corners {
    //     top-left "show-hud"
    //     top-right "show-workspace-grid"
    //     bottom-left "toggle-scratchpad"
    //     bottom-right "show-hotkey-overlay"
    // }
}

output "HDMI-A-1" {
    // mode "3440x1440@100"
    position x=0 y=-4160
    scale 1.0
    transform "normal"
    variable-refresh-rate on-demand=true
}

output "HDMI-A-2" {
    mode "3840x2160@60"
    position x=0 y=2080
    scale 2.666667
    transform "270"
}
'' else if hostName == "deskette" then ''
// VM — Proxmox's virtual display (bochs-drm/QEMU std VGA) only offers a
// fixed EDID mode list, no exact 1366x768. 1360x768 is the closest 16:9
// match available.
output "Virtual-1" {
    mode "1920x1080@60"
}

// Force rendering on the passed-through Intel GPU (hardware acceleration)
// instead of the bochs-drm virtual display adapter (card0), which has no
// render node and would otherwise force slow software rendering.
debug {
    render-drm-device "/dev/dri/renderD128"
}
'' else if hostName == "airbook" then ''
// 2560x1600 panel: 1920x1200 of workspace, the same width as mishy's screen.
output "eDP-1" {
    position x=0 y=0
    scale 1.333333
}

// USB-C monitor (1920x1080), above the laptop.
output "DP-1" {
    position x=0 y=-1080
}
'' else ''
output "eDP-1" {
    mode "1920x1080@60"
    position x=0 y=0
    scale 1.0
    transform "normal"
    variable-refresh-rate on-demand=true
    focus-at-startup
}
''}

layout {
    default-column-display "normal"
    gaps 5
    center-focused-column "never"
    // empty-workspace-above-first

    preset-column-widths {
        proportion 0.33333
        proportion 0.5
        proportion 0.66667
    }
    
    default-column-width { proportion 0.5; }
    
    focus-ring {
        // off
        width 2
        // active-color "#1e7bb8"
        // active-color "#FF6666"
        active-color "#953553"
        // inactive-color "#1a1a1a"
    }
    
    // border {
    //     off
    //     width 2
    //     active-color "#1e7bb8"
    //     inactive-color "#1a1a1a"
    // }

    // shadow {
    //     on
    //     softness 30
    //     spread 5
    //     offset x=0 y=5
    //     draw-behind-window true
    //     color "#00000070"
    // }

    tab-indicator {
        // off
        hide-when-single-tab
        place-within-column
        gap 5
        width 4
        length total-proportion=0.95
        position "right"
        gaps-between-tabs 32
        corner-radius 4
        // active-color "red"
        // inactive-color "gray"
        urgent-color "blue"

        // active-gradient from="#80c8ff" to="#bbddff" angle=45
        // active-gradient from="#A95C68" to="#FFA500" angle=45
        // active-gradient from="#A95C68" to="#FF5C00" angle=45
        active-gradient from="#A95C68" to="#FF8100" angle=45

        inactive-gradient from="#202020" to="#606060" angle=45 relative-to="workspace-view"

        urgent-gradient from="#800" to="#a33" angle=45

        // color "#ffc87f80"
        // gradient from="#ffbb6680" to="#ffc88080" angle=45 relative-to="workspace-view"
    }

    insert-hint {
        off
    }

    struts {
      left 0
      right 0
      top 2.5
      bottom 2.5
    }
}

// Workspace definitions (niri doesn't support monitor assignments like Hyprland)
${if hostName == "mishy" then ''
workspace "1" {
    open-on-output "eDP-1"
}

workspace "2" {
    open-on-output "HDMI-A-1"
}

workspace "10" {
    open-on-output "HDMI-A-2"
}
'' else ''
// No workspace-to-output pinning needed for single-monitor setups
''}

prefer-no-csd

screenshot-path "~/Pictures/Screenshots/Screenshot from %Y-%m-%d %H-%M-%S.png"

hotkey-overlay {
    skip-at-startup
}

window-rule {
  match app-id="zen-beta" title="Bitwarden"
  min-width 470
  max-width 470
}

window-rule {
  match app-id="zen-twilight" title="Bitwarden"
  min-width 470
  max-width 470
}

window-rule {
  match app-id="chromium-browser"
  default-column-width { fixed 1271; }
  open-focused false
}

window-rule {
  match app-id="GLava"
  open-floating true
  open-focused false
  focus-ring {
    off
  }
  border {
    off
  }
  shadow {
    off
  }
  default-floating-position x=394 y=982 relative-to="top-left"
  default-column-width { fixed 1130; }
  default-window-height { fixed 49; }
}

// Let scrcpy open floating so niri respects its own requested window
// size (device aspect ratio, capped at --max-size) instead of forcing
// it into the tiled column width/height.
window-rule {
  match app-id="scrcpy"
  open-floating true
}

// window-rule {
//     match app-id="^org\.gnome\.Nautilus$"
//     default-column-width { fixed 800; }
// }
//
// window-rule {
//     match title="^(Volume Control)$"
//     default-column-width { fixed 800; }
//     open-floating true
// }
//
// window-rule {
//     match title="^(Picture-in-Picture)$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^polkit"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^fuzzel$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^nwg-look$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^pavucontrol$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^keepassxc$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^org\\\.gnome\\\.Settings$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^file-roller$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^Pcmanfm$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^obs$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^wdisplays$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^zathura$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^zoom$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^Lxappearance$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^ncmpcpp$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^viewnior$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^gucharmap$"
//     open-floating true
// }
//
// window-rule {
//     match app-id="^gnome-font$"
//     open-floating true
// }
//
// window-rule {
//     match title="^(Media viewer)$"
//     open-floating true
// }
//
// window-rule {
//     match title="^(Firefox — Sharing Indicator)$"
//     open-floating true
// }
//
// window-rule {
//     match title="^(GLava)$"
//     open-floating true
// }

${if noctalia then ''
// Unoffloaded like hyprlock/swayosd were, so the shell stays on the Intel GPU.
spawn-at-startup ${lib.optionalString nvidia ''"nvidia-unoffload" ''}"noctalia"
spawn-at-startup "${hex-dictation}" "start"

window-rule {
  match app-id="dev.noctalia.Noctalia"
  open-floating true
  default-column-width { fixed 1080; }
  default-window-height { fixed 920; }
}

// Lets notification actions and clicks focus the sending window.
debug {
  honor-xdg-activation-with-invalid-serial
}
'' else ''
spawn-at-startup "waybar"
spawn-at-startup "hyprpaper"
spawn-at-startup "hypridle"
spawn-at-startup "gammastep" "-O" "4300" "-r" "-m" "wayland"
spawn-at-startup "lxqt-policykit-agent"
spawn-sh-at-startup "swayosd-server"
''}
spawn-at-startup "${ntfy-desktop}"
spawn-at-startup "xhost" "+local:"
spawn-at-startup "tailscale" "systray"
${if hostName == "deskette" then ''
// Sunshine disabled (2026-07-26) — its live capture pipeline was the sole
// cause of every host hard-lockup found during GPU passthrough debugging.
// Chromium via CDP never crashed and keeps the iGPU for rendering only.
spawn-sh-at-startup "${chromium-cdp-launcher}/bin/chromium-cdp-launcher"
'' else ""}

environment {
    ELECTRON_OZONE_PLATFORM_HINT "auto"
    XDG_CURRENT_DESKTOP "niri"
    XDG_SESSION_DESKTOP "niri" 
    XDG_SESSION_TYPE "wayland"
    QT_FONT_DPI "74"
    SAL_USE_VCLPLUGIN "qt5"
    QT_SCALE_FACTOR "1"
    SAL_FORCEDPI "70"
    MOZ_USE_XINPUT2 "1"
    DISPLAY ":0"
  ${lib.optionalString (osConfig.hardware.nvidia.enabled or false) ''
    LIBVA_DRIVER_NAME "nvidia"
    GBM_BACKEND "nvidia-drm"
    __GLX_VENDOR_LIBRARY_NAME "nvidia"
    WLR_NO_HARDWARE_CURSORS "1"
    WLR_DRM_NO_ATOMIC "1"
  ''}
}

cursor {
    xcursor-theme "BreezeX-RosePine-Linux"
    xcursor-size 27

    hide-when-typing
    hide-after-inactive-ms 1000
}

binds {
    Mod+Shift+Slash { show-hotkey-overlay; }
    // Applications
    Mod+B repeat=false { spawn "zen-beta"; }
    Mod+Q { spawn "ghostty"; }
    Mod+C repeat=false { close-window; }
    // Mod+Ctrl+C repeat=false { spawn "sh" "-c" "kill -9 $(niri msg focused-window | jq -r '.pid // empty')"; }
    Mod+Ctrl+C repeat=false { spawn-sh "kill -9 $(niri msg --json focused-window | jq -r '.pid // empty')"; }
    Mod+E repeat=false { spawn "nemo"; }
    Mod+V repeat=false { toggle-window-floating; }
    Mod+Shift+V repeat=false { switch-focus-between-floating-and-tiling; }
    Mod+T repeat=false { toggle-column-tabbed-display; }

    Mod+Escape allow-inhibiting=false { toggle-keyboard-shortcuts-inhibit; }
    Mod+Ctrl+Escape { quit; }

    // Focus movement (vi-like)
    Mod+H { focus-column-left; }
    Mod+L { focus-column-right; }
    Mod+K { focus-window-up; }
    Mod+J { focus-window-down; }

    // Move windows
    Mod+Ctrl+H { move-column-left; }
    Mod+Ctrl+L { move-column-right; }
    Mod+Ctrl+K { move-window-up; }
    Mod+Ctrl+J { move-window-down; }

    Mod+Shift+K { move-column-to-workspace-up; }
    Mod+Shift+J { move-column-to-workspace-down; }

    Mod+Shift+P { power-off-monitors; }

    // Workspaces
    Mod+1 { focus-workspace 1; }
    Mod+2 { focus-workspace 2; }
    Mod+3 { focus-workspace 3; }
    Mod+4 { focus-workspace 4; }
    Mod+5 { focus-workspace 5; }
    Mod+6 { focus-workspace 6; }
    Mod+7 { focus-workspace 7; }
    Mod+8 { focus-workspace 8; }
    Mod+9 { focus-workspace 9; }
    Mod+0 { focus-workspace 10; }
    
    // F-key workspaces (11-22)
    Mod+F1 { focus-workspace 11; }
    Mod+F2 { focus-workspace 12; }
    Mod+F3 { focus-workspace 13; }
    Mod+F4 { focus-workspace 14; }
    Mod+F5 { focus-workspace 15; }
    Mod+F6 { focus-workspace 16; }
    Mod+F7 { focus-workspace 17; }
    Mod+F8 { focus-workspace 18; }
    Mod+F9 { focus-workspace 19; }
    Mod+F10 { focus-workspace 20; }
    Mod+F11 { focus-workspace 21; }
    Mod+F12 { focus-workspace 22; }

    // Move to workspace
    Mod+Shift+1 repeat=false { move-column-to-workspace 1; }
    Mod+Shift+2 repeat=false { move-column-to-workspace 2; }
    Mod+Shift+3 repeat=false { move-column-to-workspace 3; }
    Mod+Shift+4 repeat=false { move-column-to-workspace 4; }
    Mod+Shift+5 repeat=false { move-column-to-workspace 5; }
    Mod+Shift+6 repeat=false { move-column-to-workspace 6; }
    Mod+Shift+7 repeat=false { move-column-to-workspace 7; }
    Mod+Shift+8 repeat=false { move-column-to-workspace 8; }
    Mod+Shift+9 repeat=false { move-column-to-workspace 9; }
    Mod+Shift+0 repeat=false { move-column-to-workspace 10; }
    
    // Move to F-key workspaces (11-22)
    Mod+Shift+F1 repeat=false { move-column-to-workspace 11; }
    Mod+Shift+F2 repeat=false { move-column-to-workspace 12; }
    Mod+Shift+F3 repeat=false { move-column-to-workspace 13; }
    Mod+Shift+F4 repeat=false { move-column-to-workspace 14; }
    Mod+Shift+F5 repeat=false { move-column-to-workspace 15; }
    Mod+Shift+F6 repeat=false { move-column-to-workspace 16; }
    Mod+Shift+F7 repeat=false { move-column-to-workspace 17; }
    Mod+Shift+F8 repeat=false { move-column-to-workspace 18; }
    Mod+Shift+F9 repeat=false { move-column-to-workspace 19; }
    Mod+Shift+F10 repeat=false { move-column-to-workspace 20; }
    Mod+Shift+F11 repeat=false { move-column-to-workspace 21; }
    Mod+Shift+F12 repeat=false { move-column-to-workspace 22; }

    // Scroll through workspaces
    Mod+Page_Up repeat=false { focus-workspace-up; }
    Mod+Page_Down repeat=false { focus-workspace-down; }

    Mod+Shift+Page_Up repeat=false { move-column-to-workspace-up; }
    Mod+Shift+Page_Down repeat=false { move-column-to-workspace-down; }

    // Last workspace
    Mod+grave repeat=false { focus-workspace-previous; }

    // Rename focused workspace (empty name clears it)
    Mod+N repeat=false { spawn "${rename-workspace}"; }
    
    // Special workspace equivalents
    // Mod+Return { focus-workspace "empty"; }

    // Launchers (force Wayland mode by unsetting DISPLAY)
    Ctrl+Semicolon { spawn-sh "ROFI_WIDTH=700 ROFI_LINES=10 rofi -show combi"; }
    Ctrl+Apostrophe { spawn "rofi-bluetooth"; }
    Ctrl+Shift+Apostrophe { spawn-sh "ROFI_WIDTH=700 ROFI_LINES=10 rofi -show filebrowser"; }
    Ctrl+Shift+Semicolon { spawn-sh "ROFI_WIDTH=700 ROFI_LINES=10 rofi -show run"; }
    Ctrl+M { spawn-sh "ROFI_WIDTH=850 rofi-pulse-select sink"; }
    Ctrl+Shift+M { spawn-sh "ROFI_WIDTH=950 rofi-pulse-select source"; }
    Ctrl+BracketRight { spawn-sh "rofimoji"; }
    Ctrl+Backslash { spawn-sh "rofi -show calc -no-show-match -no-sort -automatic-save-to-history -calc-command-history -calc-command \"echo -n '{result}' | wl-copy\""; }
    
    // Fullscreen
    F11 { fullscreen-window; }
    Mod+Ctrl+F11 { toggle-windowed-fullscreen; }

    // Screenshots
    Print { screenshot; }
    Shift+Print { screenshot-screen; }
    Mod+Print { screenshot-window; }

${if noctalia then ''
    // Notifications
    Ctrl+Shift+Q { spawn "noctalia" "msg" "panel-toggle" "control-center" "notifications"; }
    Ctrl+Shift+X { spawn "noctalia" "msg" "notification-clear-active"; }
    Mod+Tab { spawn "noctalia" "msg" "notification-invoke-latest"; }

    // Audio
    XF86AudioRaiseVolume allow-when-locked=true { spawn "noctalia" "msg" "volume-up" "2"; }
    XF86AudioLowerVolume allow-when-locked=true { spawn "noctalia" "msg" "volume-down" "2"; }
    XF86AudioMute allow-when-locked=true { spawn "noctalia" "msg" "volume-mute"; }
    F7 allow-when-locked=true { spawn "noctalia" "msg" "volume-up" "2"; }
    F6 allow-when-locked=true { spawn "noctalia" "msg" "volume-down" "2"; }

    // Input volume controls
    Shift+XF86AudioRaiseVolume { spawn "noctalia" "msg" "mic-volume-up" "5"; }
    Shift+XF86AudioLowerVolume { spawn "noctalia" "msg" "mic-volume-down" "5"; }
    Shift+XF86AudioMute { spawn "noctalia" "msg" "mic-mute"; }
    Shift+F7 { spawn "noctalia" "msg" "mic-volume-up" "5"; }
    Shift+F6 { spawn "noctalia" "msg" "mic-volume-down" "5"; }

    // Brightness (the ScreenPad backlight isn't tied to an output Noctalia knows, so use brightnessctl)
    XF86MonBrightnessUp { spawn "noctalia" "msg" "brightness-up" "eDP-1" "5"; }
    XF86MonBrightnessDown { spawn "noctalia" "msg" "brightness-down" "eDP-1" "5"; }

    // Record the screen with Hex's pen on, press again to stop. Ctrl + the dictation key below.
    Ctrl+${if hostName == "airbook" then "XF86AudioMicMute" else "F12"} repeat=false { spawn-sh "if hex annotate status --json | jq -e '.state == \"idle\"' >/dev/null; then hex annotate draw; else hex annotate stop; fi"; }

${if hostName == "airbook" then ''
    Shift+XF86MonBrightnessUp { spawn "noctalia" "msg" "keyboard-backlight-up"; }
    Shift+XF86MonBrightnessDown { spawn "noctalia" "msg" "keyboard-backlight-down"; }

    // Dictation key (F5 without Fn). A toggle, as niri has no key-release binds.
    XF86AudioMicMute repeat=false { spawn "${hex-dictation}"; }

    // Spotlight key (F4 without Fn), as the MacBook has no Print key.
    XF86Search { screenshot; }
    Shift+XF86Search { screenshot-screen; }
    Mod+XF86Search { screenshot-window; }
'' else ''
    // Dictation
    F12 repeat=false { spawn "${hex-dictation}"; }

    Shift+XF86MonBrightnessUp { spawn "brightnessctl" "-d" "asus*screenpad" "set" "5%+"; }
    Shift+XF86MonBrightnessDown { spawn "brightnessctl" "-d" "asus*screenpad" "set" "5%-"; }
''}

    // Media control (the MacBook has one play/pause key, which only sends XF86AudioPlay)
    XF86AudioPlay allow-when-locked=true { spawn "noctalia" "msg" "media" "${if hostName == "airbook" then "toggle" else "play"}"; }
    XF86AudioPause allow-when-locked=true { spawn "noctalia" "msg" "media" "pause"; }
    F10 allow-when-locked=true { spawn "noctalia" "msg" "media" "toggle"; }
'' else ''
    // Notifications
    // Ctrl+Shift+Q { spawn-sh "niri msg action do-screen-transition && swaync-client -t"; }
    Ctrl+Shift+Q { spawn "swaync-client" "-t"; }
    Ctrl+Shift+X { spawn "swaync-client" "--hide-latest"; }
    Mod+Tab { spawn "swaync-client" "-a"; }

    // Audio
    XF86AudioRaiseVolume allow-when-locked=true { spawn "swayosd-client" "--output-volume" "+2"; }
    XF86AudioLowerVolume allow-when-locked=true { spawn "swayosd-client" "--output-volume" "-2"; }
    XF86AudioMute allow-when-locked=true { spawn "swayosd-client" "--output-volume" "mute-toggle"; }
    F7 allow-when-locked=true { spawn "swayosd-client" "--output-volume" "+2"; }
    F6 allow-when-locked=true { spawn "swayosd-client" "--output-volume" "-2"; }

    // Input volume controls
    Shift+XF86AudioRaiseVolume { spawn "swayosd-client" "--input-volume" "+5"; }
    Shift+XF86AudioLowerVolume { spawn "swayosd-client" "--input-volume" "-5"; }
    Shift+XF86AudioMute { spawn "swayosd-client" "--input-volume" "mute-toggle"; }
    Shift+F7 { spawn "swayosd-client" "--input-volume" "+5"; }
    Shift+F6 { spawn "swayosd-client" "--input-volume" "-5"; }

    // Brightness
    XF86MonBrightnessUp { spawn "swayosd-client" "--device" "intel_backlight" "--brightness" "raise"; }
    XF86MonBrightnessDown { spawn "swayosd-client" "--device" "intel_backlight" "--brightness" "lower"; }
    Shift+XF86MonBrightnessUp { spawn "swayosd-client" "--device" "asus::screenpad" "--brightness" "raise"; }
    Shift+XF86MonBrightnessDown { spawn "swayosd-client" "--device" "asus::screenpad" "--brightness" "lower"; }

    // Media control
    XF86AudioPlay allow-when-locked=true { spawn "swayosd-client" "--playerctl=play"; }
    XF86AudioPause allow-when-locked=true { spawn "swayosd-client" "--playerctl=pause"; }
    F10 allow-when-locked=true { spawn "swayosd-client" "--playerctl=play-pause"; }
''}

    // Per-app volume controls
    Ctrl+XF86AudioRaiseVolume { spawn-sh "wpctl set-volume -l 1.0 -p $(niri msg --json focused-window | jq -r '.pid // empty') 2%+; notify-send -u low -t 1000 -r 10 \"2%+ Volume for $(niri msg --json focused-window | jq -r '.title // \"Unknown\"')\""; }
    Ctrl+XF86AudioLowerVolume { spawn-sh "wpctl set-volume -l 1.0 -p $(niri msg --json focused-window | jq -r '.pid // empty') 2%-; notify-send -u low -t 1000 -r 10 \"2%- Volume for $(niri msg --json focused-window | jq -r '.title // \"Unknown\"')\""; }
    Ctrl+XF86AudioMute { spawn-sh "wpctl set-mute -p $(niri msg --json focused-window | jq -r '.pid // empty') toggle; notify-send -u low -t 1000 -r 10 \"Toggle Mute for $(niri msg --json focused-window | jq -r '.title // \"Unknown\"')\""; }
    Ctrl+F7 { spawn-sh "wpctl set-volume -l 1.0 -p $(niri msg --json focused-window | jq -r '.pid // empty') 2%+; notify-send -u low -t 1000 -r 10 \"2%+ Volume for $(niri msg --json focused-window | jq -r '.title // \"Unknown\"')\""; }
    Ctrl+F6 { spawn-sh "wpctl set-volume -l 1.0 -p $(niri msg --json focused-window | jq -r '.pid // empty') 2%-; notify-send -u low -t 1000 -r 10 \"2%- Volume for $(niri msg --json focused-window | jq -r '.title // \"Unknown\"')\""; }
    Ctrl+F10 { spawn-sh "wpctl set-mute -p $(niri msg --json focused-window | jq -r '.pid // empty') toggle; notify-send -u low -t 1000 -r 10 \"Toggle Mute for $(niri msg --json focused-window | jq -r '.title // \"Unknown\"')\""; }

    XF86AudioNext allow-when-locked=true { spawn "playerctl" "next"; }
    XF86AudioPrev allow-when-locked=true { spawn "playerctl" "previous"; }
    F8 allow-when-locked=true { spawn "playerctl" "previous"; }
    F9 allow-when-locked=true { spawn "playerctl" "next"; }

    // Window management (group management from Hyprland - niri doesn't have groups but these are window navigation)
    // Mod+Shift+Tab { focus-window-up-or-column-left; }
    // Alt+Tab { focus-window-down-or-column-right; }
    
    // Group management keybindings (niri doesn't support groups, but keeping window navigation)
    Mod+G { focus-window-down-or-column-right; }

    // Additional window management (niri equivalents)
    Mod+P { center-column; }
    Mod+BracketLeft { consume-or-expel-window-left; }
    Mod+BracketRight { consume-or-expel-window-right; }

    // Layout management
    Mod+Comma { consume-window-into-column; }
    Mod+Period { expel-window-from-column; }

    Mod+R { switch-preset-column-width; }
    Mod+Shift+R { switch-preset-window-height; }
    Mod+F { maximize-column; }
    Mod+Ctrl+F { expand-column-to-available-width; }

    // Finer width adjustments.
    // This command can also:
    // * set width in pixels: "1000"
    // * adjust width in pixels: "-5" or "+5"
    // * set width as a percentage of screen width: "25%"
    // * adjust width as a percentage of screen width: "-10%" or "+10%"
    // Pixel sizes use logical, or scaled, pixels. I.e. on an output with scale 2.0,
    // set-column-width "100" will make the column occupy 200 physical screen pixels.
    Alt+Shift+L { set-column-width "+30"; }
    Alt+Shift+H { set-column-width "-30"; }
    Alt+Ctrl+L { set-column-width "+90"; }
    Alt+Ctrl+H { set-column-width "-90"; }

    // Finer height adjustments when in column with other windows.
    Alt+Shift+K { set-window-height "+30"; }
    Alt+Shift+J { set-window-height "-30"; }
    Alt+Ctrl+K { set-window-height "+90"; }
    Alt+Ctrl+J { set-window-height "-90"; }

    // Open/close the Overview: a zoomed-out view of workspaces and windows.
    // You can also move the mouse into the top-left hot corner,
    // or do a four-finger swipe up on a touchpad.
    Mod+O repeat=false { toggle-overview; }
    
    // Resize functionality - use column width switching and window movement instead
    // Mod+Shift+R { switch-preset-column-width; }
    
    // Mouse bindings for window management
    Mod+WheelScrollDown { focus-workspace-down; }
    Mod+WheelScrollUp { focus-workspace-up; }
    Mod+Shift+WheelScrollDown { move-column-to-workspace-down; }
    Mod+Shift+WheelScrollUp { move-column-to-workspace-up; }

    Mod+WheelScrollRight      { focus-column-right; }
    Mod+WheelScrollLeft       { focus-column-left; }
    Mod+Ctrl+WheelScrollRight { move-column-right; }
    Mod+Ctrl+WheelScrollLeft  { move-column-left; }
    
    // Caps lock indicator (removed - invalid syntax in niri)

    Mod+Ctrl+Shift+K repeat=false { move-workspace-up; }
    Mod+Ctrl+Shift+J repeat=false { move-workspace-down; }
    
    // Monitor management keybindings
    Mod+W repeat=false { focus-monitor-up; }
    Mod+A repeat=false { focus-monitor-left; }
    Mod+S repeat=false { focus-monitor-down; }
    Mod+D repeat=false { focus-monitor-right; }
    Mod+Shift+W repeat=false { move-column-to-monitor-up; }
    Mod+Shift+A repeat=false { move-column-to-monitor-left; }
    Mod+Shift+S repeat=false { move-column-to-monitor-down; }
    Mod+Shift+D repeat=false { move-column-to-monitor-right; }
    Mod+Ctrl+W repeat=false { move-workspace-to-monitor-up; }
    Mod+Ctrl+A repeat=false { move-workspace-to-monitor-left; }
    Mod+Ctrl+S repeat=false { move-workspace-to-monitor-down; }
    Mod+Ctrl+D repeat=false { move-workspace-to-monitor-right; }
}

window-rule {
    geometry-corner-radius 5 5 5 5
    clip-to-geometry true
    // baba-is-float true
}

// Indicate screencasted windows with red colors.
window-rule {
    match is-window-cast-target=true

    focus-ring {
        active-color "#f38ba8"
        inactive-color "#7d0d2d"
    }

    border {
        inactive-color "#7d0d2d"
    }

    shadow {
        color "#7d0d2d70"
    }

    tab-indicator {
        active-color "#f38ba8"
        inactive-color "#7d0d2d"
    }
}

gestures {
    // dnd-edge-view-scroll {
    //     trigger-width 30
    //     delay-ms 100
    //     max-speed 1500
    // }
    hot-corners {
        off
    }
}

animations {
    // Uncomment to turn off all animations.
    // You can also put "off" into each individual animation to disable it.
    // off

    // Slow down all animations by this factor. Values below 1 speed them up instead.
    // slowdown 3.0

    // Individual animations.

    workspace-switch {
        spring damping-ratio=1.0 stiffness=1000 epsilon=0.0001
    }

    window-open {
        duration-ms 150
        curve "ease-out-expo"
    }

    window-close {
        duration-ms 150
        curve "ease-out-quad"
    }

    horizontal-view-movement {
        spring damping-ratio=1.0 stiffness=800 epsilon=0.0001
    }

    window-movement {
        spring damping-ratio=1.0 stiffness=800 epsilon=0.0001
    }

    window-resize {
        spring damping-ratio=1.0 stiffness=800 epsilon=0.0001
    }

    config-notification-open-close {
        spring damping-ratio=0.6 stiffness=1000 epsilon=0.001
    }

    exit-confirmation-open-close {
        spring damping-ratio=0.6 stiffness=500 epsilon=0.01
    }

    screenshot-ui-open {
        duration-ms 200
        curve "ease-out-quad"
    }

    overview-open-close {
        spring damping-ratio=1.0 stiffness=800 epsilon=0.0001
    }
}

// animations {
//     slowdown 1.0
//     window-open {
//         duration-ms 150
//         curve "ease-out-expo"
//     }
//     window-close {
//         duration-ms 150
//         curve "ease-out-expo"
//     }
//     horizontal-view-movement {
//         duration-ms 200
//         curve "ease-out-expo"
//     }
//     workspace-switch {
//         duration-ms 200
//         curve "ease-out-expo"
//     }
//     window-movement {
//         duration-ms 200
//         curve "ease-out-expo"
//     }
//     window-resize {
//         duration-ms 200
//         curve "ease-out-expo"
//     }
// }

// overview {
//    zoom 0.5
//     workspace-shadow {
//         off
//     }
// }
  '';

  services = {
    hyprpaper = {
      enable = !noctalia;
      settings = {
        ipc = "on";
        splash = false;
        preload = [
          (builtins.toString sunrise)
          (builtins.toString sakura)
          (builtins.toString cactus)
        ];
        wallpaper =
          if hostName == "mishy" then [
            {
              monitor = "eDP-1";
              path = builtins.toString sunrise;
              fit_mode = "cover";
            }
            {
              monitor = "HDMI-A-1";
              path = builtins.toString sakura;
              fit_mode = "cover";
            }
            {
              monitor = "HDMI-A-2";
              path = builtins.toString cactus;
              fit_mode = "cover";
            }
          ] else [
            {
              # Empty monitor string applies to any monitor without explicit
              # config — needed since deskette (VM) has no fixed output name.
              monitor = "";
              path = builtins.toString sunrise;
              fit_mode = "cover";
            }
          ];
      };
    };
    hypridle = {
      enable = !noctalia;
      settings = {
        general = {
          before_sleep_cmd = "pidof hyprlock || hyprlock --immediate";
          ignore_dbus_inhibit = false;
        };
        listener = [
          {
            timeout = 1800;
            on-timeout = "hyprlock";
          }
          {
            timeout = 3600;
            on-timeout = "hyprctl dispatch dpms off";
            on-resume = "hyprctl dispatch dpms on && (pidof swayosd-server || swayosd-server)";
          }
        ];
      };
    };
  };

  home.file = {
    hyprlock = {
      source = ../hyprland/hypr/hyprlock.conf;
      target = "${config.home.homeDirectory}/.config/hypr/hyprlock.conf";
    };
  };
}
