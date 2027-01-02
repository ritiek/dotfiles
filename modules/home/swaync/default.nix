{ lib, pkgs, osConfig, hostName, ... }:
let
  # XXX: Patch swaync with PR #712 (invoke default action support).
  # Remove this override once nixpkgs has swaync 0.12.7, the first release with it.
  # https://github.com/ErikReider/SwayNotificationCenter/pull/712
  swaync-pr-712 = builtins.fetchurl {
    url = "https://github.com/ErikReider/SwayNotificationCenter/pull/712.diff";
    sha256 = "12pmiwa0c20gbplcqjm4m7l6k5irwilwvmvs4yk1sgqv7faqgcka";
  };
  swaync-patched = pkgs.swaynotificationcenter.overrideAttrs (old: {
    patches = (old.patches or []) ++ [ swaync-pr-712 ];
  });
in
{
  # home.packages = with pkgs; [
  #   swaynotificationcenter
  # ];
  # home.file.swaync = {
  #   source =  ./swaync;
  #   target = "${config.home.homeDirectory}/.config/swaync";
  #   # Doesn't work.
  #   # onChange = "sh -c '${pkgs.swaynotificationcenter}/bin/swaync-client --reload-config'";
  # };
  # options.services.swaync = {
  #   enable = true;
  #   settings = builtins.fromJSON (builtins.readFile ../chezmoi/dot_config/swaync/config.json);
  #   style = builtins.readFile ../chezmoi/dot_config/swaync/style.css;
  # };

  services.swaync = {
    enable = true;
    package = swaync-patched;

    settings = {
      positionX = "right";
      positionY = "top";
      control-center-positionX = "right";
      control-center-positionY = "none";
      control-center-margin-top = 8;
      control-center-margin-bottom = 8;
      control-center-margin-right = 8;
      control-center-margin-left = 8;
      control-center-width = 500;
      control-center-height = 600;
      fit-to-screen = true;
      layer = "overlay";
      control-center-layer = "overlay";
      cssPriority = "user";
      notification-icon-size = 64;
      notification-body-image-height = 100;
      notification-body-image-width = 200;
      notification-inline-replies = true;
      notification-grouping = false;
      timeout = 5;
      timeout-low = 2;
      timeout-critical = 0;
      notification-window-width = 500;
      keyboard-shortcuts = true;
      image-visibility = "when-available";
      transition-time = 200;
      hide-on-clear = true;
      hide-on-action = true;
      script-fail-notify = true;

      scripts = {
        focus-window = {
          exec = "swaync-focus-window";
          run-on = "action";
        };
      };

      widgets = [
        "inhibitors"
        "title"
        "dnd"
        "notifications"
      ] ++ lib.optionals ((osConfig.services.pulseaudio.enable or false) || (osConfig.services.pipewire.enable or false)) [
        "volume"
      ] ++ lib.optionals ((osConfig.services.pulseaudio.enable or false) || (osConfig.services.pipewire.enable or false)) [
        "mpris"
      ] ++ lib.optionals (builtins.elem hostName ["mishy"]) [
        "backlight"
      ];

      widget-config = {
        inhibitors = {
          text = "Inhibitors";
          button-text = "Clear All";
          clear-all-button = true;
        };
        title = {
          text = "Notifications";
          clear-all-button = true;
          button-text = "Clear All";
        };
        volume = {
          label = "󰕾";
        };
        backlight = {
          label = "󰃟";
        };
        dnd = {
          text = "Do Not Disturb";
        };
        label = {
          max-lines = 5;
          text = "Label Text";
        };
        mpris = {
          image-size = 96;
          image-radius = 12;
        };
      };
    };

    style = ''
      /*
       * vim: ft=less
       */

      @define-color cc-bg rgba(42, 42, 42, 0.8);

      @define-color noti-border-color rgba(255, 255, 255, 0.15);
      @define-color noti-bg rgba(55, 55, 55, 0.8);
      @define-color noti-bg-hover rgba(65, 65, 65, 0.8);
      @define-color noti-bg-focus rgba(68, 68, 68, 0.6);
      @define-color noti-close-bg rgba(255, 255, 255, 0.1);
      @define-color noti-close-bg-hover rgba(255, 255, 255, 0.15);

      @define-color mpris-album-art-overlay rgba(0, 0, 0, 0.55);
      @define-color mpris-button-hover rgba(0, 0, 0, 0.50);

      @define-color bg-selected rgb(0, 128, 255);

      .testing {
        background-color: red;
      }

      .notification-row {
        transition: all 200ms ease;
        outline: none;
        margin-bottom: 4px;
        border-radius: 12px;
      }
      .notification-row:hover {
        background: transparent;
      }

      .control-center .notification-row:focus,
      .control-center .notification-row:hover {
        opacity: 1;
        background: transparent;
      }

      .notification-row:focus .notification,
      .notification-row:hover .notification {
        /* box-shadow: 0 1px 3px 1px rgba(0, 0, 0, 0.5); */
        /* box-shadow: 0px 0px 0px 3px @bg-selected; */
        box-shadow: none;
      }

      .control-center .notification {
        box-shadow: none;
      }

      .control-center .notification-row {
        opacity: 0.5;
      }

      .notification {
        transition: all 200ms ease;
        border-radius: 12px;
        margin: 6px 6px;
        /* box-shadow: 0 1px 3px 1px rgba(0, 0, 0, 0.5); */
        box-shadow: none;
        padding: 0;
      }

      /* Uncomment to enable specific urgency colors
      .low {
        background: yellow;
        padding: 6px;
        border-radius: 12px;
      }

      .normal {
        background: green;
        padding: 6px;
        border-radius: 12px;
      }

      .critical {
        background: red;
        padding: 6px;
        border-radius: 12px;
      }
      */

      .notification-content {
        background: transparent;
        padding: 6px;
        border-radius: 12px;
      }

      .close-button {
        background: @noti-close-bg;
        color: white;
        text-shadow: none;
        padding: 0;
        border-radius: 100%;
        margin-top: 10px;
        margin-right: 10px;
        box-shadow: none;
        border: none;
        min-width: 24px;
        min-height: 24px;
      }

      .close-button:hover {
        box-shadow: none;
        background: @noti-close-bg-hover;
        transition: all 0.15s ease-in-out;
        border: none;
      }

      .notification-default-action,
      .notification-action {
        padding: 4px;
        margin: 0;
        box-shadow: none;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        color: white;
        transition: all 200ms ease;
      }

      .notification-default-action:hover,
      .notification-action:hover {
        -gtk-icon-effect: none;
        background: @noti-bg-hover;
      }

      .notification-default-action {
        border-radius: 12px;
      }

      /* When alternative actions are visible */
      .notification-default-action:not(:only-child) {
        border-bottom-left-radius: 0px;
        border-bottom-right-radius: 0px;
      }

      .notification-action {
        border-radius: 0px;
        border-top: none;
        border-right: none;
      }

      /* add bottom border radius to eliminate clipping */
      .notification-action:first-child {
        border-bottom-left-radius: 12px;
      }

      .notification-action:last-child {
        border-bottom-right-radius: 12px;
        border-right: 1px solid @noti-border-color;
      }

      .image {
      }

      .body-image {
        margin-top: 6px;
        background-color: white;
        border-radius: 12px;
      }

      .summary {
        font-size: 16px;
        font-weight: bold;
        background: transparent;
        color: white;
        text-shadow: none;
      }

      .time {
        font-size: 16px;
        font-weight: bold;
        background: transparent;
        color: white;
        text-shadow: none;
        margin-right: 18px;
      }

      .body {
        font-size: 15px;
        font-weight: normal;
        background: transparent;
        color: white;
        text-shadow: none;
      }

      .control-center {
        background: @cc-bg;
        border-radius: 12px;
        background-clip: border-box;
        padding: 4px;
        /* box-shadow: 0 0 0 1px rgba(0, 0, 0, 0.3), 0 1px 3px 1px rgba(0, 0, 0, 0.7), 0 2px 6px 2px rgba(0, 0, 0, 0.3); */
        box-shadow: none;
      }

      .control-center-list {
        background: transparent;
      }

      .control-center-list-placeholder {
        opacity: 0.5;
      }

      .floating-notifications {
        background: transparent;
      }

      /* Window behind control center and on all other monitors */
      .blank-window {
        background: transparent;
      }

      /*** Widgets ***/

      /* Title widget */
      .widget-title {
        margin: 8px;
        font-size: 1.5rem;
      }
      .widget-title > button {
        font-size: initial;
        color: white;
        text-shadow: none;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        box-shadow: none;
        border-radius: 12px;
      }
      .widget-title > button:hover {
        background: @noti-bg-hover;
      }

      /* DND widget */
      .widget-dnd {
        margin: 8px;
        font-size: 1.1rem;
      }
      .widget-dnd > switch {
        font-size: initial;
        border-radius: 12px;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        box-shadow: none;
      }
      .widget-dnd > switch:checked {
        background: @bg-selected;
      }
      .widget-dnd > switch slider {
        background: @noti-bg-hover;
        border-radius: 12px;
      }

      /* Label widget */
      .widget-label {
        margin: 8px;
      }
      .widget-label > label {
        font-size: 1.1rem;
      }

      /* Mpris widget */
      .widget-mpris {
        /* The parent to all players */
      }
      .widget-mpris-player {
        padding: 16px;
        margin: 16px;
        background-color: @mpris-album-art-overlay;
        border-radius: 12px;
        box-shadow: 0px 0px 10px rgba(0, 0, 0, 0.5);
      }
      .widget-mpris-album-art {
        border-radius: 12px;
        box-shadow: 0px 0px 10px rgba(0, 0, 0, 0.75);
      }
      .widget-mpris-player button:hover {
        /* The media player buttons (play, pause, next, etc...) */
        background: @noti-bg-hover;
      }
      .widget-mpris > box > button {
        /* Change player side buttions */
      }
      .widget-mpris > box > button:disabled {
        /* Change player side buttions insensitive */
      }
      .widget-mpris-title {
        font-weight: bold;
        font-size: 1.25rem;
      }
      .widget-mpris-subtitle {
        font-size: 1.1rem;
      }

      /* Buttons widget */
      .widget-buttons-grid {
        padding: 8px;
        margin: 8px;
        border-radius: 12px;
        background-color: @noti-bg;
      }

      .widget-buttons-grid>flowbox>flowboxchild>button{
        background: @noti-bg;
        border-radius: 12px;
      }

      .widget-buttons-grid>flowbox>flowboxchild>button:hover {
        background: @noti-bg-hover;
      }

      /* Menubar widget */
      .widget-menubar>box>.menu-button-bar>button {
        border: none;
        background: transparent;
        background: red;
      }

      /* .AnyName { Name defined in config after #
       *   background-color: @noti-bg;
       *   padding: 8px;
       *   margin: 8px;
       *   border-radius: 12px;
       * }
       * 
       * .AnyName>button {
       *   background: transparent;
       *   border: none;
       * }
       * 
       * .AnyName>button:hover {
       *   background-color: @noti-bg-hover;
       * }
       */

      .topbar-buttons>button { /* Name defined in config after # */
        border: none;
        background: transparent;
        background: blue;
      }

      /* Volume widget */

      .widget-volume {
        background-color: @noti-bg;
        padding: 8px;
        margin: 8px;
        border-radius: 12px;
      }

      /* Backlight widget */
      .widget-backlight {
        background-color: @noti-bg;
        padding: 8px;
        margin: 8px;
        border-radius: 12px;
      }

      /* Title widget */
      .widget-inhibitors {
        margin: 8px;
        font-size: 1.5rem;
      }
      .widget-inhibitors > button {
        font-size: initial;
        color: white;
        text-shadow: none;
        background: @noti-bg;
        border: 1px solid @noti-border-color;
        box-shadow: none;
        border-radius: 12px;
      }
      .widget-inhibitors > button:hover {
        background: @noti-bg-hover;
      }
    '';
  };
}
