# airbook

MacBook Air M2 (`Mac14,2`) running NixOS from an external USB SSD. macOS stays on the internal
disk and stays the default startup system.

Apple's firmware can't boot from USB, so the internal disk carries a 3 GB Asahi boot stub:

iBoot -> m1n1 (stub) -> `m1n1/boot.bin` on the internal ESP (m1n1, device trees, U-Boot)
-> systemd-boot, kernel and `/` on the SSD

## Writing the SSD

```sh
# On an aarch64 machine:
$ nix build /etc/nixos#airbook-image
$ sudo dd if=result/airbook.raw of=/dev/disk/by-id/<ssd> bs=4M conv=fsync status=progress
```

Run `blkdiscard` on the SSD first: without it this one drops to 1-2 MB/s.

The image has no free space, so before mounting it grow partition 2 with `sfdisk`. Then mount
the `airbook` partition and:

- run `btrfs filesystem resize max <mountpoint>`;
- put the host keys in `/etc/ssh/ssh_host_ed25519_key` and `/etc/ssh/ssh_host_mldsa44_ed25519_key`
  (mode 600);
- put `airbook_age_key` from `machines/secrets.yaml` in `/var/lib/sops-nix/key.txt` (mode 600).
  It is the sops identity: without it there is no login password, Wi-Fi or Tailscale;
- put a checkout of this repo in `/etc/nixos`.

## Boot stub

1. Back up macOS, then free 3.1 GB. The installer's own resize wants to free more than 10 GB:

   ```sh
   $ diskutil apfs resizeContainer disk0s2 limits
   $ sudo diskutil apfs resizeContainer disk0s2 <current size minus 3.1 GB>
   ```

2. Run `curl https://alx.sh | sh` in Terminal. Pick `f`, then "UEFI environment only", and name
   it NixOS. Stop at the prompt to shut down.
3. From another Terminal tab, replace `m1n1/boot.bin` on the new internal ESP with the one from
   the SSD's `AIRBOOT` partition, keeping the old file. Asahi's stock U-Boot leaves USB drives
   attached at power-on dead in Linux (https://github.com/AsahiLinux/linux/issues/554).
4. Plug the SSD straight into the Mac. If macOS offers to initialise it, choose Ignore.
5. Shut down, hold the power button, pick NixOS and follow the prompts.
6. The installer makes NixOS the default, and from then on the startup screen can't start macOS
   (see below). Once NixOS boots, run `sudo asahi-bless --set-boot-macos`. From then on, hold the
   power button to start NixOS.

Never accept an offer to reinstall macOS. Shut down, hold the power button and pick macOS.

If U-Boot doesn't find the SSD, press a key at its countdown and run `usb reset`, then
`bootmenu -e`; also try the other port. If Linux starts but waits for the root disk, unplug and
replug the SSD.

## Getting back to macOS

While NixOS is the default, holding the power button loads the stub's macOS 13.5 recovery. It can't
select macOS 14.8.9: the startup screen's Continue button just comes back, Startup Disk says
`SDErrorDomain error 104`, and `bless` says `Symbol not found: _OBJC_CLASS_$_LPStaticMedia`.
Your macOS is fine. Make it the default from Linux instead:

- if NixOS boots: `sudo asahi-bless --set-boot-macos`, then restart;
- if it doesn't: pick "Switch startup back to macOS" in the SSD's boot menu. It runs from the initrd
  alone and saves `tomacos.log` and `dmesg.txt` to the SSD's `AIRBOOT` partition.

## Living with it

- Log in and run `exec niri-session`.
- Suspend is disabled: waking up resets USB, which would disconnect `/`. Shut down instead.
- Unplugging the SSD while running crashes the system.
- `nixos-rebuild` also updates `m1n1/boot.bin` on the internal ESP and keeps the previous one as
  `boot.bin.old`. If a new one doesn't boot, put that back from macOS.
