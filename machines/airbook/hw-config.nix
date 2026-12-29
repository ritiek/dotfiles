{ config, lib, pkgs, modulesPath, inputs, ... }:

let
  inherit (config.system.build) toplevel;
  systemdBoot = "${pkgs.systemd}/lib/systemd/boot/efi/systemd-bootaa64.efi";
  # Not repart's own CopyFiles: it follows store paths that are symlinks.
  rootFs =
    (pkgs.callPackage ../../modules/radxa-zero3/make-btrfs-fs.nix {
      storePaths = [ toplevel ];
      volumeLabel = "airbook";
      uuid = "b5a1c7de-6c0e-4f0b-9d3e-1f1c2a7e0a1b";
    }).overrideAttrs (old: {
      buildCommand = builtins.replaceStrings
        [ "mkfs.btrfs -L" ] [ "mkfs.btrfs --compress zstd:3 -L" ]
        old.buildCommand;
    });
in
{
  imports = [
    inputs.apple-silicon.nixosModules.default
    "${modulesPath}/image/repart.nix"
    ./to-macos.nix
  ];

  nixpkgs.hostPlatform = "aarch64-linux";
  hardware.asahi.enable = true;

  # rofi-pulse-select (Ctrl+M) moves every stream, including the speaker and mic DSP's own.
  # WirePlumber then destroys the DSP, leaving no speakers until it is restarted.
  nixpkgs.overlays = [
    (_: prev: {
      asahi-audio = prev.asahi-audio.overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          find $out/share/asahi-audio -name '*.json' -exec sed -i \
            's/"node.dont-fallback": "true",/& "node.dont-move": "true",/' {} +
          grep -q node.dont-move $out/share/asahi-audio/j413/graph.json
          grep -q node.dont-move $out/share/asahi-audio/j413/mic.json
        '';
      });
    })
  ];

  # Asahi's experimental branch for monitors over USB-C, only on the left-front port.
  # Not a specialisation: the device tree that enables it is in boot.bin, which every
  # boot entry shares.
  boot.kernelPackages =
    let
      asahiPkgs = config.hardware.asahi.pkgs;
      version = "7.3.10";
    in
    lib.mkForce (asahiPkgs.linuxPackagesFor (asahiPkgs.linux-asahi.kernel.override {
      buildLinux = args: asahiPkgs.buildLinux (args // {
        inherit version;
        pname = "linux-asahi-fairydust";
        modDirVersion = version;
        src = asahiPkgs.fetchFromGitHub {
          owner = "AsahiLinux";
          repo = "linux";
          rev = "31f16a7e405993631cefda7a90e7c902f105b5f5"; # fairydust, 2026-12-21
          hash = "sha256-FEE6avgsWqFVTn75AePl//XuWR3QcAuFaz0jvU6ZEaw=";
        };
      });
    }));

  # u: no UAS for the SSD, the main suspect for it hanging under heavy I/O.
  # p: if it doesn't say whether it has a write cache, assume so, or flushes get skipped.
  boot.kernelParams = [ "usb-storage.quirks=2109:0716:up" ];
  # The USB SSD's driver without the quirk above; the Asahi module only lists usb-storage.
  boot.initrd.availableKernelModules = [ "uas" ];
  # The root account has no password, so a failed boot would otherwise be a dead end.
  boot.initrd.systemd.emergencyAccess = true;
  systemd.services.emergency.environment.SYSTEMD_SULOGIN_FORCE = "1";

  boot.initrd.systemd.extraBin = {
    sg_vpd = "${pkgs.sg3_utils}/bin/sg_vpd";
    sg_readcap = "${pkgs.sg3_utils}/bin/sg_readcap";
  };
  # The SSD first shows up at USB 2 speed, then drops off and returns as a new USB 3 device
  # a few seconds later. Unlocking / before that leaves it on a disk that no longer exists.
  boot.initrd.systemd.services.wait-usb3 = {
    description = "Wait for the SSD to reconnect at USB 3 speed";
    wantedBy = [ "systemd-cryptsetup@AIRBOOK.service" ];
    before = [ "systemd-cryptsetup@AIRBOOK.service" ];
    after = [ "dev-disk-by\\x2dlabel-AIRBOOK.device" ];
    unitConfig.DefaultDependencies = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for i in $(seq 1 100); do
        dev=$(readlink -f /dev/disk/by-label/AIRBOOK || true)
        if [ -b "$dev" ]; then
          sys=$(readlink -f "/sys/class/block/$(basename "$dev")" || true)
          p=$sys
          while [ "''${p#/sys/}" != "$p" ] && [ ! -e "$p/speed" ]; do p=$(dirname "$p"); done
          speed=$(cat "$p/speed" 2>/dev/null || echo 0)
          # The unlock fails if systemd hasn't noticed the new device yet.
          if [ "''${speed%.*}" -ge 5000 ] &&
            [ "$(systemctl show -P SysFSPath 'dev-disk-by\x2dlabel-AIRBOOK.device')" = "$sys" ]; then
            # Without UAS the kernel doesn't ask the SSD about these, so it would get no TRIM
            # and count as a hard disk. Has to happen before the unlock, which copies both.
            disk=$(dirname "$sys")
            echo unmap > "$disk"/device/scsi_disk/*/provisioning_mode
            echo 0 > "$disk/queue/rotational"
            # The SSD's USB adapter rejected every TRIM until it had been asked for these.
            sg_vpd -p lbpv "/dev/$(basename "$disk")"
            sg_vpd -p bl "/dev/$(basename "$disk")"
            sg_readcap -l "/dev/$(basename "$disk")"
            exit 0
          fi
        fi
        sleep 0.2
      done
      echo "SSD did not reach USB 3 speed, continuing anyway"
    '';
  };

  boot.loader.systemd-boot = {
    enable = true;
    extraInstallCommands = ''
      # The Mac boots the boot.bin on its internal ESP, not the one on /boot.
      if [ -e /proc/device-tree/chosen/asahi,efi-system-partition ]; then
        (
          set -e
          PATH=${pkgs.coreutils}/bin:${pkgs.diffutils}/bin:${pkgs.util-linux}/bin
          esp=$(mktemp -d)
          mount -t vfat "PARTUUID=$(tr -d '\0' < /proc/device-tree/chosen/asahi,efi-system-partition)" "$esp"
          trap 'umount "$esp" && rmdir "$esp"' EXIT
          if ! cmp -s ${config.system.build.m1n1} "$esp/m1n1/boot.bin"; then
            cp ${config.system.build.m1n1} "$esp/m1n1/boot.bin.new"
            cp "$esp/m1n1/boot.bin" "$esp/m1n1/boot.bin.old"
            sync -f "$esp"
            mv "$esp/m1n1/boot.bin.new" "$esp/m1n1/boot.bin"
          fi
        )
      fi
    '';
  };

  # Unlocked by the YubiKey (PIN and touch) or, without one, the passphrase.
  boot.initrd.luks.devices.AIRBOOK = {
    device = "/dev/disk/by-label/AIRBOOK";
    allowDiscards = true; # this SSD crawls without TRIM
    crypttabExtraOpts = [ "fido2-device=auto" "token-timeout=10s" ];
  };
  # libcryptsetup's own token support asks for the YubiKey's PIN even when none is plugged in.
  boot.initrd.systemd.services."systemd-cryptsetup@AIRBOOK" = {
    overrideStrategy = "asDropin";
    environment.SYSTEMD_CRYPTSETUP_USE_TOKEN_MODULE = "0";
  };

  fileSystems."/" = {
    device = "/dev/mapper/AIRBOOK";
    fsType = "btrfs";
    options = [ "noatime" "compress-force=zstd:3" ];
    autoResize = true;
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/AIRBOOT";
    fsType = "vfat";
    # nofail: only rebuilds need it, so a slow USB port shouldn't stop the boot.
    options = [ "fmask=0077" "dmask=0077" "nofail" ];
  };

  # Waking from suspend resets the USB controller, which pulls / out from under
  # the running system: https://github.com/AsahiLinux/linux/issues/497
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  # `nix build /etc/nixos#airbook-image`, see README.md for writing it to the SSD.
  image.repart = {
    enable = true;
    name = "airbook";
    partitions = {
      "10-esp" = {
        contents = {
          "/EFI/BOOT/BOOTAA64.EFI".source = systemdBoot;
          # Without this copy, rebuilds never update systemd-boot.
          "/EFI/systemd/systemd-bootaa64.efi".source = systemdBoot;
          "/EFI/nixos/kernel.efi".source = "${toplevel}/kernel";
          "/EFI/nixos/initrd.efi".source = "${toplevel}/initrd";
          "/loader/loader.conf".source = pkgs.writeText "loader.conf" ''
            timeout 5
            console-mode keep
          '';
          # Named like the entries NixOS writes, so the first rebuild replaces it.
          "/loader/entries/nixos-generation-1.conf".source = pkgs.writeText "nixos-generation-1.conf" ''
            title NixOS
            version Generation 1
            linux /EFI/nixos/kernel.efi
            initrd /EFI/nixos/initrd.efi
            options init=${toplevel}/init ${toString config.boot.kernelParams}
          '';
          "/m1n1/boot.bin".source = config.system.build.m1n1;
        };
        repartConfig = {
          Type = "esp";
          Format = "vfat";
          Label = "AIRBOOT";
          SizeMinBytes = "1G";
        };
      };
      "20-root".repartConfig = {
        Type = "root";
        Label = "airbook";
        CopyBlocks = "${rootFs}";
      };
    };
  };

  # First boot of the image: register the store.
  boot.postBootCommands = ''
    if [ -f /nix-path-registration ]; then
      ${config.nix.package.out}/bin/nix-store --load-db < /nix-path-registration &&
        ${config.nix.package.out}/bin/nix-env -p /nix/var/nix/profiles/system --set /run/current-system &&
        rm /nix-path-registration
    fi
  '';
}
