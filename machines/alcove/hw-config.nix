# Hardware/boot-chain wiring for alcove (Radxa Cubie A7S, Allwinner A733 /
# sun60iw2). This is the aarch64-SBC equivalent of what radrubble's
# hw-config.nix does for the Zero 3W (rockchip.uBoot + kernelPackages +
# WiFi driver) - except this board has no dedicated nixos-hardware-style
# helper flake (no mainline A733 support at all, see
# RADXA_CUBIE_A7S_NIXOS_PLAN.md), so everything here is hand-rolled:
# custom kernel (linux-cubie-a7s.nix), vendor U-Boot blobs
# (uboot-cubie-a7s.nix), board DTS/bootloader (cubie-a7s.nix), and the
# out-of-tree USB WiFi driver (aic8800-usb.nix).
{ config, lib, pkgs, modulesPath, ... }:

let
  ubootCubieA7S = pkgs.callPackage ./uboot-cubie-a7s.nix { };
  # Same mount options as pilab's NIXOS_SD and HOMELAB_MEDIA.
  subvol = name: {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "btrfs";
    options = [ "defaults" "noatime" "nodiscard" "noautodefrag" "ssd" "space_cache=v2" "compress-force=zstd:3" "subvol=${name}" ];
  };
in
{
  imports = [
    ./cubie-a7s.nix
    ./aic8800-usb.nix
    ./accel.nix
    ./browser.nix
    "${modulesPath}/installer/sd-card/sd-image-aarch64.nix"
  ];

  boot.consoleLogLevel = 8;
  boot.supportedFilesystems = [ "ntfs" ];
  # CDC-NCM batches Ethernet frames per USB transfer; ECM (g_ether) sends one
  # per transfer. To switchwrt at MTU 1500: 1.16/0.86 -> 2.10/1.54 Gbit/s.
  boot.kernelModules = [ "g_ncm" ];

  # Allow shell access through UART.
  systemd.services."serial-getty@ttyAS0".wantedBy = [ "getty.target" ];

  # The USB 3 link is a port of switchwrt's br-lan, like a device on its LAN
  # socket: alcove is 192.168.3.3 (outside the DHCP pool) with switchwrt
  # (192.168.3.1) as gateway, so br-lan clients reach it bridged and house
  # clients routed. MTU stays 1500 to match the bridge.
  networking.interfaces.usb0.ipv4.addresses = [{
    address = "192.168.3.3";
    prefixLength = 24;
  }];

  # Internet via switchwrt over the USB 3 link (switchwrt is wired to the
  # ONT), WiFi only as fallback: the 2.4 GHz link (72 Mbit/s) was saturated
  # by Attic uploads, which left LAN access to alcove at <1 Mbit/s and
  # ~260 ms. Routes on a link-down interface are skipped, so unplugging the
  # cable or switchwrt rebooting falls back to WiFi's default route.
  networking.interfaces.usb0.ipv4.routes = [
    {
      address = "0.0.0.0";
      prefixLength = 0;
      via = "192.168.3.1";
      options.metric = "100";
    }
    # The house LAN over USB too: WiFi's connected 192.168.2.0/24 route
    # (metric 600) otherwise wins over the default route for it, so traffic
    # to house machines, Tailscale's included, would leave over WiFi.
    {
      address = "192.168.2.0";
      prefixLength = 24;
      via = "192.168.3.1";
      options.metric = "100";
    }
    # Table 100 (see the rule below).
    { address = "192.168.3.0"; prefixLength = 24; options.table = "100"; }
    { address = "0.0.0.0"; prefixLength = 0; via = "192.168.3.1"; options.table = "100"; }
  ];
  # Replies from the USB address go back over USB. House hosts reach
  # 192.168.3.3 through switchwrt but share WiFi's subnet, so the connected
  # wlan0 route would otherwise send the replies over WiFi. Priority 100:
  # before netbird's "lookup main suppress_prefixlength 0" at 105.
  networking.localCommands = ''
    ip rule del from 192.168.3.3 lookup 100 priority 100 2>/dev/null || true
    ip rule add from 192.168.3.3 lookup 100 priority 100
  '';
  boot.kernel.sysctl."net.ipv4.conf.all.ignore_routes_with_linkdown" = 1;
  # A globally administered host MAC makes switchwrt's usbnet name the link
  # eth2 rather than usb0, which switchwrt keeps for phone tethering (WAN).
  boot.extraModprobeConfig = ''
    options g_ncm host_addr=0c:a7:5e:00:00:01 dev_addr=0e:a7:5e:00:00:02
  '';

  # Every IRQ lands on cpu0, and at USB 3 speed the gadget's dwc3 interrupt
  # plus usb0's receive softirq saturated it (~570 Mbit/s from switchwrt).
  # dwc3 on cpu7 (A76) and usb0 RPS on cpu6 (A76): ~1.1 Gbit/s each way.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="usb0", ATTR{queues/rx-0/rps_cpus}="40", RUN+="${pkgs.writeShellScript "usbc2-dwc3-irq-affinity" ''
      irq=$(${pkgs.gawk}/bin/awk '/ dwc3$/ { sub(":", "", $1); print $1 }' /proc/interrupts)
      [ -n "$irq" ] && echo 80 > /proc/irq/$irq/smp_affinity
    ''}"
  '';

  # nixos/modules/system/activation/top-level.nix defaults this option to
  # `config.boot.kernelPackages.kernel.target`, which real nixpkgs kernel
  # derivations get "for free" from buildLinux's own passthru. Our
  # hand-rolled linux-cubie-a7s.nix derivation isn't built via buildLinux
  # (it can't be - Radxa's out-of-tree source tree needs a custom
  # unpack/merge step buildLinux has no hook for), so it has no `.target`
  # attribute and this default fails to evaluate. Set it explicitly to
  # match the filename linux-cubie-a7s.nix's installPhase actually
  # produces (`cp arch/arm64/boot/Image $out/Image`).
  system.boot.loader.kernelFile = "Image";

  # nixos/modules/installer/sd-card/sd-image-aarch64.nix pulls in
  # nixos/modules/profiles/base.nix, which unconditionally forces
  # evaluation of `config.boot.kernelPackages.zfs` (a real, multi-output
  # nixpkgs derivation) to decide `boot.supportedFilesystems.zfs`'s
  # default - our custom single-output linux-cubie-a7s.nix kernel has no
  # `.dev`/`.zfs`-style outputs, so this errors with "attribute 'dev'
  # missing" before boot.zfs.package's own value is ever consulted. We
  # don't need base.nix's bundled btrfs/cifs/f2fs/ntfs/xfs/fuse tooling for
  # this minimal headless image anyway.
  #
  # Separately, nixos/modules/tasks/filesystems/ext.nix unconditionally
  # lists BOTH "ext2" and "ext4" as loadable boot.initrd.availableKernelModules,
  # but our defconfig compiles both CONFIG_EXT2_FS=y and CONFIG_EXT4_FS=y
  # directly into the kernel Image (not as separate .ko files), so the
  # initrd module-closure computation fails looking for module files that
  # will never exist. Neither filesystem needs modprobing here, so disable
  # ext.nix entirely and just pull in the e2fsprogs fsck tools it would
  # have added via fsPackages.
  disabledModules = [ "profiles/base.nix" "tasks/filesystems/ext.nix" ];
  system.fsPackages = [ pkgs.e2fsprogs ];

  # nixos/modules/installer/sd-card/sd-image.nix unconditionally sets
  # `hardware.enableAllHardware = true;`, which gates in
  # nixos/modules/hardware/all-hardware.nix - a huge generic "any x86/any
  # storage controller" module list (3w-9xxx, megaraid_sas, aacraid, etc.)
  # meant for install media on arbitrary hardware. Our minimal defconfig
  # doesn't build any of it, so the initrd modprobe closure check fails.
  # None of this hardware exists on this embedded ARM SBC.
  # NOTE: `boot.initrd.includeDefaultModules = false;` alone (already set
  # in cubie-a7s.nix) is NOT sufficient on its own to fix this - this
  # `mkForce false` is the actual fix.
  hardware.enableAllHardware = lib.mkForce false;

  # nixos/modules/system/boot/systemd/tpm2.nix defaults
  # `boot.initrd.systemd.tpm2.enable` to true (via systemd's own
  # `withTpm2Units`) whenever systemd-in-initrd is enabled, which
  # unconditionally adds "tpm-tis"/"tpm-crb" to
  # boot.initrd.availableKernelModules. This board has no TPM chip and our
  # minimal defconfig doesn't build any TPM drivers, so the initrd
  # module-closure builder fails with "modprobe: FATAL: Module tpm-crb not
  # found". Disable it - there's no TPM to support here anyway.
  boot.initrd.systemd.tpm2.enable = false;

  sdImage = {
    compressImage = false;
    # Flashable SD card image. boot0/boot_package are raw Allwinner
    # BROM-read blobs written before the partition table gap, NOT part of
    # any partition - dd'd on at fixed byte offsets exposed via
    # uboot-cubie-a7s.nix's passthru. firmwarePartitionOffset is bumped from
    # the 8MiB default to 20MiB so boot_package (ends at ~13.4MiB) can never
    # collide with the (unused on this board) FIRMWARE partition nixpkgs'
    # sd-image module always creates.
    firmwarePartitionOffset = 20; # MiB

    postBuildCommands = ''
      dd if=${ubootCubieA7S}/boot0_sdcard.fex of=$img \
        bs=1024 seek=${toString (ubootCubieA7S.boot0Offset / 1024)} conv=notrunc
      dd if=${ubootCubieA7S}/boot_package.fex of=$img \
        bs=1M seek=${toString (ubootCubieA7S.bootPackageOffset / 1024 / 1024)} conv=notrunc
    '';
  };

  # NIXOS_SD is a KIOXIA EXCERIA G2 NVMe on the FPC PCIe slot: a fresh
  # mkfs.btrfs, rsynced from the old ext4 USB SSD. It needs a solid supply:
  # with a weak adapter or a thin cable it drops off the bus under sustained
  # writes ("controller is down; ... CSTS=0xffffffff"). Stress-tested fine on
  # the Pi 5 5.1 V/5 A adapter, and on a 5 V/3 A one with a thick cable only.
  # The old SSD was also
  # converted in place (btrfs-convert after a resize2fs shrink and regrow to
  # defragment its free space) and is kept as a spare. Never attach both: they
  # share the label.
  # sd-image.nix also sets fsType = "ext4" for "/".
  fileSystems."/" = subvol "@" // { fsType = lib.mkForce "btrfs"; };
  fileSystems."/nix" = subvol "@nix";
  fileSystems."/home" = subvol "@home";
  fileSystems."/var/lib/atticd-storage" = subvol "@atticd";

  # The NVMe driver is a module (CONFIG_BLK_DEV_NVME=m) and cubie-a7s.nix
  # turns off the default initrd modules, so the NVMe root needs it named.
  boot.initrd.availableKernelModules = [ "nvme" ];

  # When the initrd gives up (e.g. no root device), keep its journal and
  # kernel log on the microSD (initrd-log/ at the partition root, next to
  # boot/) so the failure can be read without a serial console.
  boot.initrd.systemd.services.save-initrd-log = {
    wantedBy = [ "emergency.target" ];
    unitConfig.DefaultDependencies = false;
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir -p /run/sdlog
      mount -t ext4 /dev/disk/by-label/NIXOS_UNUSED_SD /run/sdlog
      d=/run/sdlog/initrd-log/$(date +%Y%m%d-%H%M%S)
      mkdir -p $d
      journalctl -b --no-pager > $d/journal.txt 2>&1 || true
      dd if=/dev/kmsg of=$d/kmsg.txt bs=8192 iflag=nonblock status=none || true
      sync
      umount /run/sdlog
    '';
  };

  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = [ "/" ];
  };

  # /boot lives in the boot/ subdirectory of the microSD card's SECOND
  # partition (mmcblk0p2, ext4, label NIXOS_UNUSED_SD - the old SD rootfs).
  # The vendor Allwinner U-Boot (boot0/boot_package raw on the SD) reads
  # extlinux.conf ONLY from mmcblk0p2:/boot/extlinux/ - NOT from the FAT
  # FIRMWARE partition (mmcblk0p1), which it ignores entirely.
  # X-mount.subdir mounts just that subdirectory at /boot so nixos-rebuild
  # writes kernel/initrd/dtb/extlinux.conf exactly where U-Boot reads them.
  # See /etc/nixos/ALCOVE-BOOT-INCIDENT-2026-07-20.md for the full story.
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/NIXOS_UNUSED_SD";
    fsType = "ext4";
    options = [ "X-mount.subdir=boot" "nofail" ];
  };

  # Why this board cannot get switchboard's treatment (one universal image,
  # U-Boot in SPI NOR, everything else on USB/NVMe - see
  # ../switchboard/hw-config/disko.nix). Researched 2026-08-08; two
  # independent blockers, either one fatal:
  #
  # 1. There is no SPI NOR chip on the Cubie A7S. Radxa's spec sheet lists
  #    microSD + optional eMMC only, while the A5E lists "Boot Storage:
  #    On-board SPI Flash" and the A7A (same A733 SoC) lists "Boot: 8MB SPI
  #    NOR Flash". Schematic v1.10 contains no NOR part number at all (no
  #    W25Q/XM25/MX25/GD25/EN25); its only "NOR" hits are rows of the generic
  #    boot-strap resistor table, i.e. SoC capabilities, not populated parts.
  #    The SPI0-capable PC-bank pins are consumed by eMMC here (PC5->EMMC-CLK,
  #    PC6->EMMC-CMD, PC0/PC1->DS/RST, PC8..PC13->data), and PC2/PC3/PC4/PC12
  #    carry no net. The A5E can use those pins for SPI NOR precisely because
  #    it has no eMMC. Confirmed live: /proc/mtd is empty, there are no
  #    /dev/mtd* nodes, and /sys/class/spi_master is empty - the DT exposes the
  #    controllers, nothing is attached to them.
  #
  # 2. There is no mainline U-Boot or TF-A port for A733/sun60i - no
  #    MACH_SUN60I, no defconfig, no BL31 platform upstream nor in
  #    jernejsk/arm-trusted-firmware (whose a523-v4 branch is what the A5E
  #    uses), and LPDDR5 init ships only as a closed Allwinner dramlib blob.
  #    So even with a flash chip there would be no mainline SPL to put in it.
  #
  # Moving /boot to the USB SSD is separately impossible: the vendor 2018.07
  # U-Boot reads extlinux.conf only from mmcblk0p2 (see above) and has no
  # USB-storage boot path, and there is no mainline U-Boot to replace it with.
  # The split above - vendor U-Boot + /boot on microSD, rootfs on USB SSD - is
  # therefore already the most this hardware allows. Revisit only if a sun60i
  # platform appears in jernejsk/arm-trusted-firmware, which is the leading
  # indicator that mainline U-Boot support is coming.

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
