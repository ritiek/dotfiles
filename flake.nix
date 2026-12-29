{
  description = "NixOS flake for my dotfiles";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs";
    # Frozen at switchboard's last deployed nixpkgs (26.11.20260905) so fleet-wide
    # `nix flake update` doesn't move the router. Bump deliberately.
    nixpkgs-switchboard.url = "github:NixOS/nixpkgs/f5f41d5cdfadcfedb240dcaf7ab67770e8ac423c";
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    artcraft = {
      url = "github:ipeglin/artcraft-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stable.url = "github:NixOS/nixpkgs/nixos-24.05";
    unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    # local.url = "git+file:///home/ritiek/Downloads/nixpkgs";
    # local.url = "github:ritiek/nixpkgs/init-piano-rs";
    # ghostty = {
    #   url = "github:ghostty-org/ghostty";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    # habitica-nix.url = "git+file:///home/ritiek/Downloads/habitica-nix";
    # habitica-nix.url = "github:kira-bruneau/nur-packages";
    # shabitica-nix = {
    #   # url = "github:lomenzel/shabitica";
    #   url = "git+file:///home/ritiek/Downloads/shabitica";
    #   # inputs.nixpkgs.follows = "nixpkgs";
    # };
    nixpkgs-wayland = {
      url = "github:nix-community/nixpkgs-wayland";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.lib-aggregate.follows = "lib-aggregate";
      inputs.flake-compat.follows = "flake-compat";
    };

    lib-aggregate = {
      url = "github:nix-community/lib-aggregate";
      inputs.flake-utils.follows = "flake-utils";
    };

    pi400kb-nix = {
      # url = "git+file:///home/ritiek/pi400kb?submodules=1";
      url = "git+https://github.com/ritiek/pi400kb?ref=main&submodules=1";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixos-hardware.follows = "nixos-hardware";
    };

    # apollo-flake = {
    #   url = "github:nil-andreas/apollo-flake";
    #   inputs.nixpkgs.follows = "nixpkgs";
    #   inputs.flake-utils.follows = "flake-utils";
    # };

    # nixgl = {
    #   url = "github:nix-community/nixGL";
    #   inputs.nixpkgs.follows = "nixpkgs";
    #   inputs.flake-utils.follows = "flake-utils";
    # };

    home-manager = {
      url = "github:nix-community/home-manager";
      # Using my patched home-manager to let root install systemd user services.
      # url = "github:ritiek/home-manager";

      # The `follows` keyword in inputs is used for inheritance.
      # Here, `inputs.nixpkgs` of home-manager is kept consistent with
      # the `inputs.nixpkgs` of the current flake,
      # to avoid problems caused by different versions of nixpkgs.
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # home-manager-stable = {
    #   url = "github:nix-community/home-manager/release-24.05";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    # wezterm = {
    #   url = "github:wez/wezterm/main?dir=nix";
    #   # Commenting out as compilation fails (as of 10th Oct, 2024).
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    simple-nixos-mailserver = {
      url = "gitlab:simple-nixos-mailserver/nixos-mailserver";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
    };

    systems.url = "github:nix-systems/default";
    flake-compat = {
      url = "github:NixOS/flake-compat";
      flake = false;
    };

    rose-pine-hyprcursor = {
      url = "github:ndom91/rose-pine-hyprcursor";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.utils.follows = "flake-utils";
      inputs.hyprlang.follows = "hyprlang";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
    };

    nixos-generators = {
      url = "github:nix-community/nixos-generators";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprland = {
      url = "github:hyprwm/Hyprland";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
    };

    hyprutils = {
      url = "github:hyprwm/hyprutils";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
    };

    hyprlang = {
      url = "github:hyprwm/hyprlang";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
      inputs.hyprutils.follows = "hyprutils";
    };

    hyprgrass = {
      url = "github:horriblename/hyprgrass";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.hyprland.follows = "hyprland";
    };

    # Notion's official Linux app, which they only publish as a Flatpak.
    notion-desktop = {
      url = "github:AndrewFarber/notion-desktop-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Desktop app for OpenCode. llm-agents only packages its web server.
    # Pinned: 2.12.1 doesn't build, and its window can't log in to its own server, as
    # nix/gui.nix runs bundle-main.mjs without --bundle-web-server. Unpin once it does.
    openchamber = {
      url = "github:openchamber/openchamber/v2.12.0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.bun2nix.follows = "bun2nix";
      inputs.opencode.inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    nixos-raspberrypi = {
      url = "github:nvmd/nixos-raspberrypi/main";
      inputs.flake-compat.follows = "flake-compat";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rockchip = {
      url = "github:nabam/nixos-rockchip";
      inputs.utils.follows = "flake-utils";
    };

    nixarr = {
      url = "github:nix-media-server/nixarr";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.systems.follows = "systems";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
    };

    nixos-hardware.url = "github:NixOS/nixos-hardware";

    # Asahi kernel, U-Boot and audio for airbook (MacBook Air M2).
    apple-silicon = {
      url = "github:nix-community/nixos-apple-silicon";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
    };

    # Runs Windows games on Asahi without muvm (FEX + ARM64EC Wine). Keep its pinned
    # nixpkgs: following ours would miss the binary cache and rebuild Wine.
    propnix.url = "github:waltmck/propnix";

    # PiKVM daemon + the RPi kernel patches zerokvm's kernel is built with
    # (see machines/zerokvm/hw-config.nix). Only zerokvm consumes this.
    # Note that its revision feeds the kernel derivation hash, so bumping it
    # forces a kernel recompile — which must happen on a real machine, never
    # on the Pi Zero 2 W itself (4 cores, ~400MiB RAM).
    kvmd-nix.url = "github:aostanin/kvmd.nix";

    matthew-hardware = {
      url = "git+https://codeberg.org/matthewcroughan/matthew-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.disko.follows = "disko";
      inputs.flake-parts.follows = "flake-parts";
    };

    mcp-servers-nix = {
      url = "github:natsukium/mcp-servers-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lightpanda-browser = {
      url = "github:lightpanda-io/browser";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    # XXX: Switch back to vanilla rbw from nixpkgs once this PR gets merged
    # and released:
    # https://github.com/doy/rbw/pull/280
    rbw = {
      url = "github:natsukagami/rbw/fix-repeat-password-prompt";
      flake = false;
    };

    sops-shell = {
      url = "github:ritiek/sops-shell";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    opencode-prefix-editor = {
      url = "github:ritiek/opencode-prefix-editor";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rosa-flake-pkgs = {
      url = "git+https://rosa.radicle.xyz/rad:z3xKxmF48Drxap7N7D3qDChV9bPAy";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };

    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      inputs.flake-parts.follows = "flake-parts";
    };

    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
      inputs.flake-parts.follows = "flake-parts";
      inputs.bun2nix.follows = "bun2nix";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };


    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    bun2nix = {
      url = "github:nix-community/bun2nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Declarative OpenWrt image builder for switchwrt (Radxa Cubie A5E);
    # see machines/switchwrt/image.nix.  Our fork: prefetches Go modules for
    # the outermost go.mod (upstream picks netbird's nested one first).
    nix-openwrt = {
      url = "github:ritiek/nix-openwrt";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # dawarich-home-assistant = {
    #   url = "github:AlbinLind/dawarich-home-assistant";
    #   flake = false;
    # };
  };

  outputs = { self, ... }@inputs:
  let
    cache = import ./substituters.nix;
  in {
    nixConfig = {
      extra-substituters = cache.substituters;
      extra-trusted-public-keys = cache.trusted-public-keys;
    };

    packages = inputs.flake-utils.lib.eachDefaultSystemMap (system:
      let
        pkgs = import inputs.nixpkgs { inherit system; };
        version = "0.2.9";
        binaries = {
          x86_64-linux = {
            url = "https://github.com/lightpanda-io/browser/releases/download/${version}/lightpanda-x86_64-linux";
            hash = "sha256-VL65btP2Ob7MT9JjproKabYOXn4D72/lDZxjR6PqOV0=";
          };
          aarch64-linux = {
            url = "https://github.com/lightpanda-io/browser/releases/download/${version}/lightpanda-aarch64-linux";
            hash = "sha256-jKHb2a+6w2hGbpWmCHyyiFyoTN08YphxebiycL4SAic=";
          };
        };
        platformBin = binaries.${system} or null;
      in pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        # Patched Attic client used by GitHub Actions (compressed uploads).
        attic-client = (import inputs.nixpkgs {
          inherit system;
          overlays = [ (import ./modules/attic-patched-overlay.nix) ];
        }).attic-client;
      } // pkgs.lib.optionalAttrs (platformBin != null) {
        lightpanda = pkgs.stdenv.mkDerivation {
          pname = "lightpanda";
          inherit version;
          src = pkgs.fetchurl {
            url = platformBin.url;
            hash = platformBin.hash;
          };
          dontUnpack = true;
          nativeBuildInputs = [ pkgs.autoPatchelfHook ];
          buildInputs = [ pkgs.glibc ];
          installPhase = ''
            install -Dm755 $src $out/bin/lightpanda
          '';
        };

        # Allwinner FEL-mode tool, for recovering switchboard (Radxa Cubie
        # A5E) when its SPI NOR U-Boot is corrupt and no U-Boot-bearing SD
        # card is at hand. FEL is the BROM's last resort after MMC and SPI,
        # so power the board over USB-C with no SD inserted to enter it:
        #
        #   nix run .#sunxi-fel -- ver    # expect soc=00001890(A523)
        #   nix run .#sunxi-fel -- spl uboot-1gb.bin \
        #     write 0x50000000 spinor-1gb.img exe 0x4a000000
        #
        # then from U-Boot's own console over UART (115200):
        #
        #   sf probe && sf update 0x50000000 0 0x1000000 && reset
        #
        # where uboot-1gb.bin and spinor-1gb.img are the
        # switchboard-uboot-1gb and switchboard-spinor-1gb outputs below.
        # `sunxi-fel spiflash-write` cannot be used directly as it has no
        # A523 support yet, hence the detour via U-Boot's `sf` commands.
        # Same meta override upstream uses, so `nix run` picks the right
        # binary out of the multi-tool package.
        sunxi-fel = pkgs.sunxi-tools.overrideAttrs (old: {
          meta = old.meta // {
            mainProgram = "sunxi-fel";
            platforms = old.meta.platforms ++ [ system ];
          };
        });
      } // pkgs.lib.optionalAttrs (system == "aarch64-linux") (
        let
          uboot = import ./machines/switchboard/hw-config/uboot.nix { inherit pkgs; };
        in {
          # Mainline U-Boot (SPI NOR + PCIe/NVMe boot support) and the SPI
          # NOR flash image for switchboard (Radxa Cubie A5E, 1GB variant).
          # Build natively on switchboard itself (or another aarch64-linux
          # host) and `flashcp -v result /dev/mtd0` once
          # hardware.cubie-a5e.spi-nor has exposed the SPI NOR chip.
          switchboard-uboot-1gb = uboot.mainline-1gb;
          switchboard-spinor-1gb = uboot.spinor-1gb;

          # OpenWrt SD-card image for switchwrt (Radxa Cubie A5E, 1 GB).
          # Builds OpenWrt from source natively; see
          # machines/switchwrt/image.nix for details.
          #
          # Both uplink profiles are one-cable and use the same A->B helper:
          #   "dhcp"  starts in State A (the ONT routes; this box is a DHCP
          #           client) and upgrades to B opportunistically;
          #   "pppoe" pre-applies the B UCI at first boot (this box dials the
          #           ISP with the cloned WAN MAC).
          # The ONT stays in its persistent State A (both radios on); the
          # helper does the runtime bridge, 5 GHz re-MAC and PPPoE-only filter,
          # and rolls back to A if it cannot.  Flip the mode at build time.
          #
          # Updating keeping settings: prefer `sysupgrade` on the running box.
          # If you hand-build a sysupgrade.tgz for the boot partition instead,
          # leave out the "./" entry (`tar -C dir -czf x.tgz etc srv ...`):
          # preinit untars it over /, so the staging dir's owner/mode land on
          # / itself; a 0700 non-root / kills ubusd/logd and the box never
          # comes up.  The tgz is only deleted once boot finishes.
          switchwrt-sd = import ./machines/switchwrt/image.nix {
            inherit inputs pkgs;
            uplinkMode = "dhcp"; # "pppoe" = pre-apply State B at first boot
          };
        }
      )
    );

    apps = inputs.flake-utils.lib.eachDefaultSystemMap (system:
      let
        pkgs = import inputs.nixpkgs { inherit system; };

        # nixos-rebuild for minimachine (a Pi Zero W, armv6l) always targets
        # armv6l-linux via nixpkgs.crossSystem regardless of which
        # "-x86_64"/"-aarch64" nixosConfiguration variant is used - that
        # suffix only picks which arch *builds* the cross-compiled system,
        # not the deployed target. We use `nixos-rebuild switch` so the
        # config actually persists across reboots (an earlier `test`-based
        # version here did not persist and got silently reverted on
        # reboot). `switch` previously failed because bootctl errored with
        # "Failed to stat EFI binary: Value too large for defined data
        # type" (EOVERFLOW on armv6l's 32-bit stat syscall, caused by
        # bogus year-2098 mtimes on files in /boot from image creation) -
        # touch the ESP's files to a sane mtime on the target if this
        # recurs. We also can't use deploy-rs here: it has no
        # armv6l-linux activate binary to run on the target (the
        # crossSystem only affects the *system* config, not deploy-rs's
        # own tooling).
        # targetHost defaults to "<configuration's machine name>.lion-zebra.ts.net"
        # via the caller; pass it explicitly so this helper can be reused for
        # other armv6l Pi Zero W boards (e.g. bifrost) besides minimachine.
        mkMinimachineDeploy = { configuration, buildHost, targetHost }:
          {
            type = "app";
            program = toString (pkgs.writeShellScript "deploy-${configuration}" ''
              set -euo pipefail
              exec ${pkgs.nixos-rebuild}/bin/nixos-rebuild switch \
                --flake /etc/nixos#${configuration} \
                --target-host ritiek@${targetHost} \
                --build-host ${buildHost} \
                --elevate=sudo \
                "$@"
            '');
          };
      in
      pkgs.lib.optionalAttrs pkgs.stdenv.isLinux {
        deploy-minimachine-minimal-x86_64 = mkMinimachineDeploy {
          configuration = "minimachine-minimal-x86_64";
          buildHost = "mishy.lion-zebra.ts.net";
          targetHost = "minimachine.lion-zebra.ts.net";
        };
        deploy-minimachine-minimal-aarch64 = mkMinimachineDeploy {
          configuration = "minimachine-minimal-aarch64";
          buildHost = "pilab.lion-zebra.ts.net";
          targetHost = "minimachine.lion-zebra.ts.net";
        };
        deploy-minimachine-x86_64 = mkMinimachineDeploy {
          configuration = "minimachine-x86_64";
          buildHost = "mishy.lion-zebra.ts.net";
          targetHost = "minimachine.lion-zebra.ts.net";
        };
        deploy-minimachine-aarch64 = mkMinimachineDeploy {
          configuration = "minimachine-aarch64";
          buildHost = "pilab.lion-zebra.ts.net";
          targetHost = "minimachine.lion-zebra.ts.net";
        };

        # bifrost: duplicated from minimachine (same Pi Zero W hardware).
        # Uses "bifrost.lion-zebra.ts.net" as the Tailscale hostname -
        # update targetHost here if that's wrong.
        deploy-bifrost-x86_64 = mkMinimachineDeploy {
          configuration = "bifrost-minimal-x86_64";
          buildHost = "mishy.lion-zebra.ts.net";
          targetHost = "bifrost.lion-zebra.ts.net";
        };
        deploy-bifrost-aarch64 = mkMinimachineDeploy {
          configuration = "bifrost-minimal-aarch64";
          buildHost = "pilab.lion-zebra.ts.net";
          targetHost = "bifrost.lion-zebra.ts.net";
        };
      }
    );

    nixosConfigurations.mishy = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./machines/mishy
        ./machines/mishy/boot.nix
        ./machines/mishy/hw-config/fs-nvme.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@mishy" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/mishy/home/ritiek
        { _module.args.hostName = "mishy"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.mishy-usb = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./machines/mishy
        ./machines/mishy/boot.nix
        ./machines/mishy/hw-config/disko-usb.nix
        ./machines/mishy/impermanence.nix
        inputs.disko.nixosModules.disko
        inputs.impermanence.nixosModules.impermanence
        {
          networking.hostName = inputs.nixpkgs.lib.mkForce "mishy-usb";
        }
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@mishy-usb" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
      };
      modules = [
        ./machines/mishy/home/ritiek
        ./machines/mishy/home/ritiek/impermanence.nix
        inputs.impermanence.nixosModules.home-manager.impermanence
        { _module.args.hostName = "mishy-usb"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.airbook = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/airbook
        ./machines/airbook/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@airbook" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/airbook/home/ritiek
        { _module.args.hostName = "airbook"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.pilab =
      let
        # nixos-raspberrypi's bootloader module uses `disabledModules = [{ key = "..."; }]`
        # to disable the conflicting boot.loader.raspberryPi option from nixpkgs rename.nix.
        # This requires nixpkgs PR #398456 (not yet merged as of 2026-03-11) which adds a
        # `key` attribute to mkRemovedOptionModule and mkRenamedOptionModule (via doRename).
        # We re-implement the two-line patch here in pure Nix using lib.extend so that
        # nixos-raspberrypi can use our vanilla nixpkgs (26.05) instead of nvmd/nixpkgs.
        # Once PR #398456 is merged, remove this let block and set
        # `nixos-raspberrypi.inputs.nixpkgs.follows = "nixpkgs"` in inputs instead.
        patchedLib = inputs.nixpkgs.lib.extend (final: prev: {
          mkRemovedOptionModule = optionName: replacementInstructions:
            { options, ... }:
            {
              key = "removedOptionModule#" + final.concatStringsSep "_" optionName;
            } // (prev.mkRemovedOptionModule optionName replacementInstructions { inherit options; });

          doRename = args@{ from, to, ... }:
            { config, options, ... }@moduleArgs:
            {
              key = "renamedOptionModule#" + final.concatStringsSep "_" from
                  + "->" + final.concatStringsSep "_" to;
            } // (prev.doRename args (builtins.removeAttrs moduleArgs ["key"]));
        });
        nixpkgs-patched = inputs.nixpkgs // {
          lib = patchedLib // {
            nixosSystem = args: patchedLib.nixosSystem args;
          };
        };
      in
      inputs.nixos-raspberrypi.lib.nixosSystem {
        nixpkgs = nixpkgs-patched;
        specialArgs = inputs // { inherit inputs; nixos-raspberrypi = inputs.nixos-raspberrypi; };
        modules = [
          ./machines/pilab
          ./machines/pilab/hw-config.nix
        ];
      };

    homeConfigurations."ritiek@pilab" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/pilab/home/ritiek
        { _module.args.hostName = "pilab"; }
      ];
      extraSpecialArgs = inputs // {
        inherit inputs;
        homelabMediaPath = "/media/HOMELAB_MEDIA";
        everythingElsePath = "/media/EVERYTHING_ELSE";
        enableLEDs = true;
      };
    };

    homeConfigurations."immi@pilab" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/pilab/home/immi
        { _module.args.hostName = "pilab"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };
    nixosConfigurations.clawsiecats-minimal = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./machines/clawsiecats/minimal.nix
        ./machines/clawsiecats/hw-config/gpt.nix
      ];
      specialArgs = { inherit inputs; };
    };

    nixosConfigurations.clawsiecats = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./machines/clawsiecats
        ./machines/clawsiecats/hw-config/mbr.nix
      ];
      specialArgs = { inherit inputs; };
    };

    nixosConfigurations.clawsiecats-luks = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./machines/clawsiecats
        ./machines/clawsiecats/hw-config/gpt-luks.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@clawsiecats" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/clawsiecats/home/ritiek
        { _module.args.hostName = "clawsiecats"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.keyberry = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/keyberry
        ./machines/keyberry/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@keyberry" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/keyberry/home/ritiek
        { _module.args.hostName = "keyberry"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.rig = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./machines/rig
        ./machines/rig/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@rig" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/rig/home/ritiek
        { _module.args.hostName = "rig"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.deskette = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./machines/deskette
        ./machines/deskette/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@deskette" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "x86_64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/deskette/home/ritiek
        { _module.args.hostName = "deskette"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.zerostash = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/zerostash
        ./machines/zerostash/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    nixosConfigurations.nixstation = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [ ./machines/nixstation ];
      specialArgs = { inherit inputs; };
    };

    nixosConfigurations.zerokvm = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/zerokvm
        ./machines/zerokvm/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    nixosConfigurations.radrubble = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        inputs.hermes-agent.nixosModules.default
        ./machines/radrubble
        ./machines/radrubble/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@radrubble" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/radrubble/home/ritiek
        inputs.sops-nix.homeManagerModule
        { _module.args.hostName = "radrubble"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.alcove = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/alcove
        ./machines/alcove/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@alcove" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/alcove/home/ritiek
        inputs.sops-nix.homeManagerModule
        { _module.args.hostName = "alcove"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.chocomelt = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/chocomelt
        ./machines/chocomelt/hw-config.nix
        inputs.nixarr.nixosModules.default
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@chocomelt" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/chocomelt/home/ritiek
        inputs.sops-nix.homeManagerModule
        { _module.args.hostName = "chocomelt"; }
      ];
      extraSpecialArgs = { inherit inputs; everythingElsePath = "/media/EVERYTHING_ELSE"; };
    };

    nixosConfigurations.switchboard = inputs.nixpkgs-switchboard.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/switchboard
        ./machines/switchboard/hw-config
      ];
      specialArgs = { inherit inputs; };
    };

    homeConfigurations."ritiek@switchboard" = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import inputs.nixpkgs-switchboard {
        system = "aarch64-linux";
        # config.allowUnfree = true;
      };
      modules = [
        ./machines/switchboard/home/ritiek
        inputs.sops-nix.homeManagerModule
        { _module.args.hostName = "switchboard"; }
      ];
      extraSpecialArgs = { inherit inputs; };
    };

    nixosConfigurations.mangoshake = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./machines/mangoshake
        ./machines/mangoshake/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
    };

    nixosConfigurations.minimachine-minimal-x86_64 = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        {
          nixpkgs.crossSystem = {
            system = "armv6l-linux";
          };
        }
        "${inputs.nixpkgs}/nixos/modules/profiles/minimal.nix"
        ./machines/minimachine/minimal.nix
        ./machines/minimachine/hw-config.nix
      ];
    };

    nixosConfigurations.minimachine-minimal-aarch64 = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        {
          nixpkgs.crossSystem = {
            system = "armv6l-linux";
          };
        }
        "${inputs.nixpkgs}/nixos/modules/profiles/minimal.nix"
        ./machines/minimachine/minimal.nix
        ./machines/minimachine/hw-config.nix
      ];
    };

    nixosConfigurations.minimachine-x86_64 = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        {
          nixpkgs.crossSystem = {
            system = "armv6l-linux";
          };
        }
        "${inputs.nixpkgs}/nixos/modules/profiles/minimal.nix"
        ./machines/minimachine
        ./machines/minimachine/hw-config.nix
      ];
    };

    nixosConfigurations.minimachine-aarch64 = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        {
          nixpkgs.crossSystem = {
            system = "armv6l-linux";
          };
        }
        "${inputs.nixpkgs}/nixos/modules/profiles/minimal.nix"
        ./machines/minimachine
        ./machines/minimachine/hw-config.nix
      ];
    };

    nixosConfigurations.bifrost-minimal-x86_64 = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        {
          nixpkgs.crossSystem = {
            system = "armv6l-linux";
          };
        }
        "${inputs.nixpkgs}/nixos/modules/profiles/minimal.nix"
        ./machines/bifrost/minimal.nix
        ./machines/bifrost/hw-config.nix
      ];
    };

    nixosConfigurations.bifrost-minimal-aarch64 = inputs.nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        {
          nixpkgs.crossSystem = {
            system = "armv6l-linux";
          };
        }
        "${inputs.nixpkgs}/nixos/modules/profiles/minimal.nix"
        ./machines/bifrost/minimal.nix
        ./machines/bifrost/hw-config.nix
      ];
    };


    deploy.nodes.mishy = {
      hostname = "mishy.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.mishy;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.airbook = {
      hostname = "airbook.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.airbook;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.minimachine-x86_64 = {
      hostname = "minimachine.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.minimachine-x86_64;
      };
      sshUser = "ritiek";
      magicRollback = false;
      activationTimeout = 600;
    };

    deploy.nodes.minimachine-minimal-x86_64 = {
      hostname = "minimachine.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.minimachine-minimal-x86_64;
      };
      sshUser = "ritiek";
      magicRollback = false;
      activationTimeout = 600;
    };

    deploy.nodes.minimachine-aarch64 = {
      hostname = "minimachine.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.minimachine-aarch64;
      };
      sshUser = "ritiek";
      magicRollback = false;
      activationTimeout = 600;
    };

    deploy.nodes.pilab = {
      hostname = "pilab.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.pilab;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.clawsiecats = {
      hostname = "clawsiecats.omg.lol";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.clawsiecats;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.keyberry = {
      hostname = "keyberry.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.keyberry;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.rig = {
      hostname = "rig.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.rig;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.deskette = {
      hostname = "deskette.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.deskette;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.zerostash = {
      hostname = "zerostash.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.zerostash;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.nixstation = {
      hostname = "nixstation.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.nixstation;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.zerokvm = {
      hostname = "zerokvm.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.zerokvm;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.radrubble = {
      hostname = "radrubble.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.radrubble;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.alcove = {
      hostname = "alcove.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.alcove;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.chocomelt = {
      hostname = "chocomelt.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.chocomelt;
      };
      sshUser = "ritiek";
      # Activation re-runs tmpfiles, whose ownership fixes walk Jellyfin's
      # artwork over NFS (10-20 minutes, see services/nixarr.nix).
      activationTimeout = 1800;
    };

    deploy.nodes.switchboard = {
      hostname = "switchboard.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.switchboard;
      };
      sshUser = "ritiek";
    };

    deploy.nodes.mangoshake = {
      hostname = "mangoshake.lion-zebra.ts.net";
      profiles.system = {
        user = "root";
        path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.mangoshake;
      };
      sshUser = "root";
    };

    checks = builtins.mapAttrs (system: deployLib: deployLib.deployChecks self.deploy) inputs.deploy-rs.lib;


    minimal-iso = inputs.nixos-generators.nixosGenerate {
      system = "x86_64-linux";
      modules = [ ./generators/minimal.nix ];
      specialArgs = { inherit inputs; };
      format = "iso";
    };

    minimal-install-iso = inputs.nixos-generators.nixosGenerate {
      system = "x86_64-linux";
      modules = [ ./generators/minimal.nix ];
      specialArgs = { inherit inputs; };
      format = "install-iso";
    };

    minimal-qcow-efi = inputs.nixos-generators.nixosGenerate {
      system = "x86_64-linux";
      modules = [ ./generators/minimal.nix ];
      specialArgs = { inherit inputs; };
      format = "qcow-efi";
    };

    minimal-raw-efi = inputs.nixos-generators.nixosGenerate {
      system = "x86_64-linux";
      modules = [ ./generators/minimal.nix ];
      specialArgs = { inherit inputs; };
      format = "raw-efi";
    };

    mishy-iso = inputs.nixos-generators.nixosGenerate {
      system = "x86_64-linux";
      modules = [ ./machines/mishy ];
      specialArgs = { inherit inputs; };
      format = "iso";
    };

    mishy-install-iso = inputs.nixos-generators.nixosGenerate {
      system = "x86_64-linux";
      modules = [ ./machines/mishy ];
      specialArgs = { inherit inputs; };
      format = "install-iso";
    };

    mishy-raw-efi = inputs.nixos-generators.nixosGenerate {
      system = "x86_64-linux";
      modules = [ ./machines/mishy ];
      specialArgs = { inherit inputs; };
      format = "raw-efi";
    };

    airbook-image = self.nixosConfigurations.airbook.config.system.build.image;

    pilab-sd = self.nixosConfigurations.pilab.config.system.build.sdImage;

    keyberry-sd = inputs.nixos-generators.nixosGenerate {
      system = "aarch64-linux";
      modules = [
        ./machines/keyberry
        ./machines/keyberry/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
      format = "sd-aarch64";
    };

    zerostash-sd = inputs.nixos-generators.nixosGenerate {
      system = "aarch64-linux";
      modules = [
        ./machines/zerostash
        ./machines/zerostash/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
      format = "sd-aarch64";
    };

    radrubble-sd = self.nixosConfigurations.radrubble.config.system.build.sdImage;

    alcove-sd = self.nixosConfigurations.alcove.config.system.build.sdImage;

    chocomelt-sd = self.nixosConfigurations.chocomelt.config.system.build.sdImage;

    # Universal image: embeds mainline U-Boot at the offsets the BROM reads
    # off MMC, so it is self-bootable written to an SD card, and boots via
    # SPI NOR (same U-Boot build) written to USB/NVMe, which the BROM cannot
    # read at all. See hardware.cubie-a5e.uboot in
    # ./machines/switchboard/hw-config/disko.nix.
    switchboard-sd = self.nixosConfigurations.switchboard.config.system.build.sdImage;

    zerokvm-sd = self.nixosConfigurations.zerokvm.config.system.build.sdImage;
    nixstation-sd = self.nixosConfigurations.nixstation.config.system.build.sdImage;

    # NOTE: Reason for commenting this out:
    # For some reason 'sd-aarch64-installer' assigns the value of
    # `users.users.root.initialHashedPassword`, which makes the
    # machine unloggable.
    # keyberry-sd-installer = inputs.nixos-generators.nixosGenerate {
    #   system = "aarch64-linux";
    #   modules = [ ./machines/keyberry inputs.nixos-hardware.nixosModules.raspberry-pi-4 ];
    #   specialArgs = { inherit inputs; };
    #   format = "sd-aarch64-installer";
    # };

    mangoshake-sd = inputs.nixos-generators.nixosGenerate {
      system = "aarch64-linux";
      modules = [
        ./machines/mangoshake
        ./machines/mangoshake/hw-config.nix
      ];
      specialArgs = { inherit inputs; };
      format = "sd-aarch64";
    };

    minimachine-x86_64-sd =
      self.nixosConfigurations.minimachine-x86_64.config.system.build.image-with-pmbr;

    minimachine-aarch64-sd =
      self.nixosConfigurations.minimachine-aarch64.config.system.build.image-with-pmbr;

    minimachine-minimal-x86_64-sd =
      self.nixosConfigurations.minimachine-minimal-x86_64.config.system.build.image-with-pmbr;

    minimachine-minimal-aarch64-sd =
      self.nixosConfigurations.minimachine-minimal-aarch64.config.system.build.image-with-pmbr;
  };
}
