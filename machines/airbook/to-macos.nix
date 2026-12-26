# Boot menu entry that makes macOS the default startup system again, from the initrd alone.
# Needed because the stub's macOS 13.5 recovery can't select a newer macOS.
{ config, lib, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.asahi-bless ];

  boot.loader.systemd-boot = {
    # Not in EFI/nixos, which rebuilds clean up.
    extraFiles = {
      "EFI/tomacos/kernel.efi" = "${config.system.build.kernel}/${config.system.boot.loader.kernelFile}";
      "EFI/tomacos/initrd.efi" = "${config.system.build.initialRamdisk}/${config.system.boot.loader.initrdFile}";
    };
    extraEntries."tomacos.conf" = ''
      title Switch startup back to macOS
      sort-key z
      linux /EFI/tomacos/kernel.efi
      initrd /EFI/tomacos/initrd.efi
      options ${toString config.boot.kernelParams} rd.systemd.unit=tomacos.target rd.systemd.show_status=false rd.luks=no
    '';
  };

  boot.initrd.systemd = {
    extraBin.asahi-bless = lib.getExe' pkgs.asahi-bless "asahi-bless";
    extraBin.dmesg = "${pkgs.util-linux}/bin/dmesg";
    targets.tomacos = {
      requires = [ "sysinit.target" "tomacos.service" ];
      after = [ "sysinit.target" "tomacos.service" ];
      unitConfig.AllowIsolate = true;
    };
    services.tomacos = {
      description = "Make macOS the default startup system";
      unitConfig.DefaultDependencies = false;
      after = [ "systemd-udevd.service" "systemd-udev-trigger.service" ];
      serviceConfig = {
        Type = "oneshot";
        StandardOutput = "journal+console";
        StandardError = "journal+console";
        TimeoutStartSec = "infinity";
      };
      script = ''
        log=/run/tomacos.log
        say() { echo "$*"; echo "$*" >> $log; }
        esp() {
          mkdir -p /run/airboot
          timeout 20 mount -t vfat /dev/disk/by-label/AIRBOOT /run/airboot 2>/dev/null || return 1
          [ -e /run/nvram.bak ] && [ ! -e /run/airboot/nvram.bak ] && cp /run/nvram.bak /run/airboot/nvram.bak
          cp $log /run/airboot/tomacos.log
          dmesg > /run/airboot/dmesg.txt
          timeout 20 umount /run/airboot
        }
        finish() { sleep 5; esp && echo "(log saved to the SSD)" || echo "(could not save the log to the SSD)"; }
        stop() { say "STOPPED: $*"; finish; say "Take a photo, then hold the power button to turn off."; sleep infinity; }

        echo; say "=== Switching startup back to macOS ==="
        modprobe nvme-apple; modprobe spi-apple
        nv=
        for i in $(seq 1 60); do
          for m in /sys/class/mtd/mtd*; do
            case "$m" in *ro) continue;; esac
            [ -e "$m/name" ] && [ "$(cat $m/name)" = nvram ] && nv=/dev/$(basename $m)
          done
          [ -n "$nv" ] && [ -c "$nv" ] && [ -b /dev/nvme0n1p2 ] && break
          sleep 0.5
        done
        [ -b /dev/nvme0n1p2 ] || stop "internal disk not found"
        [ -n "$nv" ] && [ -c "$nv" ] || stop "startup settings (nvram) not found"
        cat $nv > /run/nvram.bak || stop "could not back up the startup settings"

        before=$(asahi-bless -d $nv --get-boot 2>&1) || stop "could not read the current default: $before"
        say "Current default: $before"
        say "$(asahi-bless -d $nv --list-volumes 2>&1)"
        [ "$before" = "Macintosh HD" ] && stop "macOS is already the default"
        out=$(asahi-bless -d $nv --set-boot-macos --yes 2>&1) || stop "asahi-bless failed: $out"
        say "$out"
        after=$(asahi-bless -d $nv --get-boot 2>&1)
        say "New default: $after"
        [ "$after" = "Macintosh HD" ] || stop "the change did not stick"
        finish
        say "DONE. Restarting into macOS in 20 seconds."
        sleep 20
        systemctl reboot
        sleep infinity
      '';
    };
  };
}
