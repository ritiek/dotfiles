{ config, inputs, pkgs, ... }:
{
  imports = [
    inputs.zen-browser.homeModules.beta
    # inputs.zen-browser.homeModules.twilight
  ];

  programs.zen-browser = {
    enable = true;
    nativeMessagingHosts = with pkgs; [
      ff2mpv-rust
    ];
    policies = {
      AppAutoUpdate = false; # Disable automatic application update
      BackgroundAppUpdate = false; # Disable automatic application update in the background, when the application is not running.
      DisableBuiltinPDFViewer = true; # Considered a security liability
      DisableFirefoxStudies = true;
      DisableFirefoxAccounts = true; # Disable Firefox Sync
      DisableFirefoxScreenshots = true; # No screenshots?
      DisableForgetButton = true; # Thing that can wipe history for X time, handled differently
      DisableMasterPasswordCreation = true; # To be determined how to handle master password
      DisableProfileImport = true; # Purity enforcement: Only allow nix-defined profiles
      DisableProfileRefresh = true; # Disable the Refresh Firefox button on about:support and support.mozilla.org
      DisableSetDesktopBackground = true; # Remove the “Set As Desktop Background…” menuitem when right clicking on an image, because Nix is the only thing that can manage the backgroud
      DisplayMenuBar = "default-off";
      DisablePocket = true;
      DisableTelemetry = true;
      DisableFormHistory = true;
      DisablePasswordReveal = true;
      DontCheckDefaultBrowser = true; # Stop being attention whore
      HardwareAcceleration = true; # Disabled as it's exposes points for fingerprinting
      OfferToSaveLogins = false; # Managed by KeepAss instead
      EnableTrackingProtection = {
        Value = true;
        Locked = true;
        Cryptomining = true;
        Fingerprinting = true;
        EmailTracking = true;
        # Exceptions = ["https://example.com"]
      };
      EncryptedMediaExtensions = {
        Enabled = true;
        Locked = true;
      };
      ExtensionUpdate = false;
      ExtensionSettings = {
        # NOTE: Enabling this seems to not even install the extensions mentioned here later.
        # "*" = {
        #   installation_mode = "blocked";
        #   blocked_install_message = "This breaks NixOS' purity!";
        # };

        # Pinned to the toolbar. Only sets where a button first appears, moving it by hand sticks.
        "{446900e4-71c2-419f-a6a7-df9c091e268b}".default_area = "navbar"; # Bitwarden
        "ff2mpv@yossarian.net".default_area = "navbar";
        "browse@anoma.ly".default_area = "navbar";
      };

      FirefoxHome = {
        Search = true;
        TopSites = true;
        SponsoredTopSites = false;
        Highlights = true;
        Pocket = false;
        SponsoredPocket = false;
        Snippets = false;
        Locked = true;
      };
      FirefoxSuggest = {
        WebSuggestions = false;
        SponsoredSuggestions = false;
        ImproveSuggest = false;
        Locked = true;
      };

      SanitizeOnShutdown = {
        Cache = true;
        Cookies = true;
        Downloads = true;
        FormData = true;
        History = true;
        Sessions = true;
        SiteSettings = true;
        OfflineApps = true;
        Locked = true;
      };

      PasswordManagerEnabled = false;

      SearchEngines = {
        PreventInstalls = true;
        Remove = [
          "bing"
        ];
      };

      SearchSuggestEnabled = false;
      ShowHomeButton = true;
    };

    profiles.ritiek = {
      id = 0;
      isDefault = true;
      name = "Ritiek Malhotra";

      extensions.packages = with pkgs.nur.repos.rycee.firefox-addons; [
        # https://nur.nix-community.org/repos/rycee/

        ublock-origin
        canvasblocker
        # Consensus is that privacy-badger makes more prone to fingerprinting.
        # privacy-badger
        unpaywall
        link-cleaner

        bitwarden
        darkreader
        kagi-search
        multi-account-containers
        violentmonkey

        movie-web
        musescore-downloader

        enhanced-github
        github-file-icons
        lovely-forks

        # print-friendly-pdf
        print-to-pdf-document

        cookies-txt
        # export-cookies-txt
        istilldontcareaboutcookies

        sponsorblock
        return-youtube-dislikes
        youtube-shorts-block
        youtube-nonstop

        # vimium-c
        # tridactyl
        web-archives
        to-deepl
        # languagetool
        ff2mpv

        tubearchivist-companion
        # Commeting this out as I moved to Readeck now.
        # karakeep

        # (buildFirefoxXpiAddon {
        #   pname = "adnauseam";
        #   version = "3.29.4";
        #   addonId = "adnauseam@rednoise.org";
        #   url = "https://addons.mozilla.org/firefox/downloads/file/5248814/adnauseam-3.29.4.xpi";
        #   sha256 = "sha256-39ny9egav4mQfV3bUDj+XAlyvyTFILX9WNgQmlCxiAQ=";
        #   meta = {};
        # })

        # (buildFirefoxXpiAddon {
        #   pname = "shiori";
        #   version = "1.8.0.1";
        #   addonId = "{c6e8bd66-ebb4-4b63-bd29-5ef59c795903}";
        #   url = "https://addons.mozilla.org/firefox/downloads/file/4588202/shiori_ext-1.8.0.1.xpi";
        #   sha256 = "sha256-Ctb8jZesK1h9rzVPjIDgJPL5fkqStnwI/0A5lBbvPec=";
        #   # set `devtools.jsonview.enabled: false`
        #   meta = {};
        # })

        (buildFirefoxXpiAddon {
          pname = "send-to-kindle";
          version = "1.3";
          addonId = "reabble.com@gmail.com";
          url = "https://addons.mozilla.org/firefox/downloads/file/3577406/push_to_kindle_2-1.3.xpi";
          sha256 = "sha256-44CHDKw/QCcXdkvUEwqmmQjjRHgTQsY6Kpy5wMUV10E=";
          meta = {};
        })

        (buildFirefoxXpiAddon {
          pname = "linkedin-feed-blocker";
          version = "0.0.4";
          addonId = "{78400a4a-b6fe-4f7d-a831-734229802784}";
          url = "https://addons.mozilla.org/firefox/downloads/file/5027474/linkedin_feed_blocker-0.0.4.xpi";
          sha256 = "sha256-vTtFyyFxubbSJyCor/pg4w6t+m0UuG93b44Hgju3sNQ=";
          meta = {};
        })

        (buildFirefoxXpiAddon {
          pname = "header-editor";
          version = "5.7.0";
          addonId = "headereditor-v3-amo@addon.firefoxcn.net";
          url = "https://addons.mozilla.org/firefox/downloads/file/5441462/header_editor_lite-5.7.0.xpi";
          sha256 = "sha256-9wpLjYBO8jcyH9hH3kT3pQgVvNEaQ4VCyoBADPGkzt4=";
          meta = {};
        })

        (buildFirefoxXpiAddon {
          pname = "readeck";
          version = "2.6.3";
          addonId = "readeck@readeck.com";
          url = "https://addons.mozilla.org/firefox/downloads/file/4751337/readeck-2.6.3.xpi";
          sha256 = "sha256-1fmxolhWEzBI/wqW99K1q+C+s86JCmGuGmT4qysPrK8=";
          meta = {};
        })

        # Bump together with the CLI in modules/home/opencode.
        (buildFirefoxXpiAddon {
          pname = "opencode-browse";
          version = "0.5.5";
          addonId = "browse@anoma.ly";
          url = "https://addons.mozilla.org/firefox/downloads/file/5512537/opencode_browse-0.5.5.xpi";
          sha256 = "sha256-996CsF7qzak769JRZaeX0LoPCHLhHn5jqdD1D1LmigM=";
          meta = {};
        })
      ];

      settings = {
        "identity.fxaccounts.enabled" = false;
        "distribution.searchplugins.defaultLocale" = "en-GB";
        "general.useragent.locale" = "en-GB";
        # Performance settings
        "gfx.webrender.all" = true; # Force enable GPU acceleration
        "media.ffmpeg.vaapi.enabled" = true;
        "widget.dmabuf.force-enabled" = true; # Required in recent Firefoxes for screencasts to work
        "toolkit.telemetry.enabled" = false;
        "geo.provider.network.url" = "https://location.services.mozilla.com/v1/geolocate?key=%MOZILLA_API_KEY%";
        "media.peerconnection.ice.default_address_only" = true;
        "network.auth.subresource-http-auth-allow" = 1;
        # Trusted DNS (TRR)
        "network.trr.mode" = 2;
        "network.trr.uri" = "https://mozilla.cloudflare-dns.com/dns-query";

        # ECH - prevent TLS connections leaking request hostname
        "network.dns.echconfig.enabled" = true;
        "network.dns.http3_echconfig.enabled" = true;

        # Crash reports
        "breakpad.reportURL" = "";
        "browser.tabs.crashReporting.sendReport" = false;

        # Auto-decline cookies
        "cookiebanners.service.mode" = 2;
        "cookiebanners.service.mode.privateBrowsing" = 2;

        "reader.parse-on-load.force-enabled" = true;

        "app.shield.optoutstudies.enabled" = false;
        "app.update.auto" = false;

        "datareporting.policy.dataSubmissionEnable" = false;
        "datareporting.policy.dataSubmissionPolicyAcceptedVersion" = 2;

        # "dom.security.https_only_mode" = true;
        # "dom.security.https_only_mode_ever_enabled" = true;

        # Disable autoplay
        "media.autoplay.default" = 5;

        # Prefer dark theme
        # "layout.css.prefers-color-scheme.content-override" = 0; # 0: Dark, 1: Light, 2: Auto

        "extensions.autoDisableScopes" = 0;
        "extensions.getAddons.showPane" = false;
        "extensions.htmlaboutaddons.recommendations.enabled" = false;
        "extensions.pocket.enabled" = false;

        "privacy.clearOnShutdown.history" = false;
        "privacy.clearOnShutdown.downloads" = false;
        "privacy.firstparty.isolate" = true;
        "privacy.resistFingerprinting" = true;
        "privacy.resistFingerprinting.letterboxing" = true;
        "privacy.resistFingerprinting.pbmode" = true;
        "privacy.trackingprotection.enabled" = true;
        "privacy.trackingprotection.pbmode.enabled" = true;
        "privacy.trackingprotection.emailtracking.enabled" = true;
        "privacy.trackingprotection.socialtracking.enabled" = true;
        "privacy.trackingprotection.cryptomining.enabled" = true;
        "privacy.trackingprotection.fingerprinting.enabled" = true;
        "privacy.webrtc.legacyGlobalIndicator" = true;
        "privacy.query_stripping.enabled" = true;
        "privacy.query_stripping.enabled.pbmode" = true;

        "browser.bookmarks.restore_default_bookmarks" = false;
        "browser.contentblocking.category" = "strict";
        "browser.ctrlTab.recentlyUsedOrder" = false;
        "browser.discovery.enabled" = false;
        "browser.safebrowsing.downloads.enabled" = false;
        "browser.search.defaultenginename" = "Google";
        "browser.search.order.1" = "Google";
        "browser.sessionstore.resume_from_crash" = true;
        "browser.shell.checkDefaultBrowser" = false;
        "browser.ssb.enabled" = true;
        "browser.aboutConfig.showWarning" = false;
        "browser.laterrun.enabled" = false;
        "browser.newtabpage.activity-stream.asrouter.userprefs.cfr.addons" = false;
        "browser.newtabpage.activity-stream.asrouter.userprefs.cfr.features" = false;
        # "browser.newtabpage.activity-stream.default.sites" = "";
        "browser.newtabpage.activity-stream.discoverystream.recentSaves.enabled" = false;
        "browser.newtabpage.activity-stream.discoverystream.spocTopsitesPlacement.enabled" = false;
        "browser.newtabpage.activity-stream.feeds.topsites" = false;
        "browser.newtabpage.activity-stream.feeds.telemetry" = false;
        "browser.newtabpage.activity-stream.feeds.snippets" = false;
        "browser.newtabpage.activity-stream.feeds.section.topstories" = false;
        "browser.newtabpage.activity-stream.feeds.discoverystreamfeed" = false;
        "browser.newtabpage.activity-stream.improvesearch.topSiteSearchShortcuts.havePinned" = "";
        "browser.newtabpage.activity-stream.improvesearch.topSiteSearchShortcuts.searchEngines" = "";
        "browser.newtabpage.activity-stream.section.highlights.includePocket" = false;
        "browser.newtabpage.activity-stream.showRecentSaves" = false;
        "browser.newtabpage.activity-stream.showSponsored" = false;
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;

        # Do not  topsites in homepage
        "browser.newtabpage.activity-stream.feeds.system.topsites" = false;
        # "browser.newtabpage.activity-stream.sectionOrder" = "";

        "browser.newtabpage.pinned" = [
          {
            title = "NixOS";
            url = "https://nixos.org";
          }
        ];
        # "browser.newtabpage.activity-stream.topSitesRows" = false;
        # "browser.newtabpage.pinned" = false;

        "browser.newtabpage.activity-stream.feeds.sections" = false;
        "browser.newtabpage.activity-stream.improvesearch.topSiteSearchShortcuts" = false;
        "browser.newtabpage.activity-stream.feeds.section.highlights" = false;
        "browser.newtabpage.activity-stream.section.highlights.includeBookmarks" = false;
        "browser.newtabpage.activity-stream.section.highlights.includeDownloads" = false;
        "browser.newtabpage.activity-stream.section.highlights.includeVisited" = false;
        "browser.newtabpage.activity-stream.telemetry" = false;
        # "webgl.disabled" = false;
        "browser.protections_panel.infoMessage.seen" = true;
        "browser.quitShortcut.disabled" = true;
        "browser.taskbar.lists.enabled" = false;
        "browser.taskbar.lists.frequent.enabled" = false;
        "browser.taskbar.lists.recent.enabled" = false;
        "browser.taskbar.lists.tasks.enabled" = false;
        "browser.toolbars.bookmarks.visibility" = "never";
        "browser.urlbar.placeholderName" = "DuckDuckGo";
        "browser.urlbar.suggest.openpage" = false;
        # "browser.startup.homepage" = "https://lesswrong.com";
        # "browser.startup.homepage" = "about:blank";
        "browser.startup.homepage" = "about:home";
        "browser.startup.page" = 3;
        "browser.search.region" = "GB"; # This is on purpose
        "browser.search.isUS" = false;
        "browser.bookmarks.showMobileBookmarks" = true;

        "font.name.monospace.x-western" = "FantasqueSansM Nerd Font Mono";
        "font.size.monospace.x-western" = 13;
        "font.minimum-size.x-western" = 14;

        "zen.view.experimental-no-window-controls" = true;
        # Open the URL bar in place on Ctrl+L, not floating in the middle of the window.
        "zen.urlbar.behavior" = "normal";
      };

      search = {
        force = true;
        default = "google";
        order = [
          "google"
          "Startpage"
          "ddg"
          "SearXNG"
          "kagi"
        ];
        engines = {
          "bing".metaData.hidden = true;
          "google".metaData.alias = "@g"; # builtin engines only support specifying one additional alias
          "Startpage" = {
            urls = [{
              template = "https://www.startpage.com/sp/search";
              params = [
                { name = "query"; value = "{searchTerms}"; }
                # { name = "language"; value = "auto"; }
              ];
            }];
            icon = "https://www.startpage.com/sp/cdn/favicons/mobile/android-icon-192x192.png";
            updateInterval = 24 * 60 * 60 * 1000; # every day
            definedAliases = [
              "@sp"
              "@startpage"
            ];
          };
          "SearXNG" = {
            urls = [{
              template = "http://pilab.lion-zebra.ts.net:6040/search";
              params = [
                { name = "q"; value = "{searchTerms}"; }
              ];
            }];
            icon = "http://pilab.lion-zebra.ts.net:6040/static/themes/simple/img/favicon.svg";
            definedAliases = [
              "@sx"
              "@searx"
            ];
          };
          "Nix Packages" = {
            urls = [{
              template = "https://search.nixos.org/packages";
              params = [
                { name = "type"; value = "packages"; }
                { name = "query"; value = "{searchTerms}"; }
              ];
            }];
            icon = "''${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
            definedAliases = [
              "@np"
              "@nixpackages"
            ];
          };
          "NixOS Options" = {
            urls = [{
              template = "https://search.nixos.org/options";
              params = [
                { name = "type"; value = "packages"; }
                { name = "query"; value = "{searchTerms}"; }
              ];
            }];
            icon = "''${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
            definedAliases = [
              "@no"
              "@nixoptions"
            ];
          };
          "NixOS Home Manager Options" = {
            urls = [{
              template = "https://home-manager-options.extranix.com";
              params = [
                { name = "query"; value = "{searchTerms}"; }
                { name = "release"; value = "master"; }
              ];
            }];
            icon = "''${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
            definedAliases = [
              "@nho"
              "@nixhomeoptions"
            ];
          };
          "NixOS Wiki" = {
            urls = [{
              template = "https://nixos.wiki/index.php";
              params = [
                { name = "search"; value = "{searchTerms}"; }
              ];
            }];
            icon = "https://nixos.wiki/favicon.png";
            updateInterval = 24 * 60 * 60 * 1000; # every day
            definedAliases = [
              "@nw"
              "@nixwiki"
            ];
          };
          "Jellyfin" = {
            urls = [{
              template = "http://pilab.lion-zebra.ts.net:8096/web/#/search.html";
              params = [
                { name = "query"; value = "{searchTerms}"; }
              ];
            }];
            icon = "http://pilab.lion-zebra.ts.net:8096/web/assets/img/icon-transparent.png";
            definedAliases = [
              "@jf"
              "@jellyfin"
            ];
          };
          "Jellyseer" = {
            urls = [{
              template = "http://pilab.lion-zebra.ts.net:5055/search";
              params = [
                { name = "query"; value = "{searchTerms}"; }
              ];
            }];
            icon = "http://pilab.lion-zebra.ts.net:5055/os_icon.svg";
            definedAliases = [
              "@js"
              "@jellyseer"
            ];
          };
          "Immich" = {
            urls = [{
              template = "http://pilab.lion-zebra.ts.net:2283/search";
              params = [
                { name = "query"; value = "{\"query\":\"{searchTerms}\"}"; }
              ];
            }];
            icon = "http://pilab.lion-zebra.ts.net:2283/favicon-144.png";
            definedAliases = [
              "@im"
              "@immich"
            ];
          };
          "PaperlessNGX" = {
            urls = [{
              template = "http://pilab.lion-zebra.ts.net:8010/documents";
              params = [
                { name = "title_content"; value = "{searchTerms}"; }
                { name = "sort"; value = "created"; }
                { name = "reverse"; value = 1; }
                { name = "page"; value = 1; }
              ];
            }];
            icon = "https://raw.githubusercontent.com/homarr-labs/dashboard-icons/refs/heads/main/svg/paperless.svg";
            definedAliases = [
              "@pa"
              "@paperless"
            ];
          };
          "YouTube" = {
            urls = [{
              template = "https://www.youtube.com/results";
              params = [
                { name = "search_query"; value = "{searchTerms}"; }
              ];
            }];
            icon = "https://www.youtube.com/s/desktop/ee47b5e0/img/logos/favicon_144x144.png";
            definedAliases = [
              "@yt"
              "@youtube"
            ];
          };
          "Invidious" = {
            urls = [{
              template = "http://pilab.lion-zebra.ts.net:6030/search";
              params = [
                { name = "q"; value = "{searchTerms}"; }
              ];
            }];
            icon = "http://pilab.lion-zebra.ts.net:6030/safari-pinned-tab.svg";
            definedAliases = [
              "@inv"
              "@invidious"
            ];
          };
        };
      };
    };
  };
}
