# Hardware configuration for Radxa Cubie A7S (Allwinner A733 / sun60iw2)
{ pkgs, lib, ... }:
let
  cubieA7SKernel = pkgs.callPackage ./linux-cubie-a7s.nix { };
in
{
  # Our kernel is single-output and built with CONFIG_MODULE_SIG disabled,
  # so it ships no modules.cer / *.ko.cer files. NixOS's modulesTree
  # aggregator (pkgs/os-specific/linux/kmod/aggregator.nix) copies and
  # concatenates those unconditionally, which fails with
  # "cannot stat .../modules.cer". Guard only that block; the depmod pass
  # is still required for out-of-tree modules (e.g. aic8800).
  nixpkgs.overlays = [
    (final: prev: {
      aggregateModules = modules:
        (prev.aggregateModules modules).overrideAttrs (_: {
          postBuild = ''
            source ${prev.stdenvNoCC}/setup

            if ! test -d "$out/lib/modules"; then
              echo "No modules found."
              exit 0
            fi

            kernelVersion=$(cd $out/lib/modules && ls -d *)
            if test "$(echo $kernelVersion | wc -w)" != "1"; then
              echo "inconsistent kernel versions: $kernelVersion"
              exit 1
            fi

            echo "kernel version is $kernelVersion"
            shopt -s extglob

            if test -w $out/lib/modules/$kernelVersion; then
              rm -f $out/lib/modules/$kernelVersion/modules.!(builtin*|order*|cer)
              ${prev.buildPackages.kmod}/bin/depmod -b $out -C $out/etc/depmod.d -a $kernelVersion
              cd -- "$out/lib/modules/$kernelVersion"

              if test -e modules.cer; then
                cp --no-preserve=mode,ownership --remove-destination \
                  -- "$(readlink -f modules.cer)" modules.cer
                sed "1,$(wc -l < modules.order)d; s/\.ko.*/.ko.cer/" modules.dep \
                    | xargs -d'\n' cat >> modules.cer
              fi
            fi
          '';
        });
    })
  ];

  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible.enable = true;

  # Vendor kernel + Radxa allwinner-bsp overlay - see linux-cubie-a7s.nix
  # for why a fully custom kernel is required (no mainline A733 support).
  boot.kernelPackages = pkgs.linuxPackagesFor cubieA7SKernel;

  hardware.enableRedistributableFirmware = true;

  # console=ttyAS0 (NOT ttyS0) is Allwinner's own serial driver naming.
  # earlycon address/UART0 mapping and console settings taken verbatim from
  # OctaneOS's working extlinux.conf (validated boot chain). DP-Alt-Mode
  # display args (cma=, video=) intentionally omitted - deferred along with
  # display bring-up to a later phase. NOTE: the base defconfig+fragment
  # DOES still compile in the BSP DRM/HDMI/eDP chain (confirmed by real
  # hardware boot) even though the DP-altmode workaround patches (1006-1010)
  # are deferred - these drivers just run unpatched/unused since no display
  # is attached.
  #
  # NOTE on console spam: the BSP sunxi-hdmi driver runs a kthread that
  # polls HPD state every ~20-50ms and logs an info-level "drm hdmi
  # detect: disconnect" line on every poll when no HDMI cable is attached
  # (headless setup). This floods the 115200-baud serial console, starving
  # the login getty on the same tty. Do NOT put a manual "loglevel=N" here -
  # nixos/modules/system/boot/kernel.nix unconditionally APPENDS its own
  # "loglevel=${toString config.boot.consoleLogLevel}" to the end of
  # boot.kernelParams, and the kernel takes the LAST duplicate cmdline
  # param - so any loglevel=N placed in this list gets silently overridden
  # by whatever `boot.consoleLogLevel` resolves to (nixos-generators'
  # sd-aarch64 format defaults this to `lib.mkDefault 7`, i.e. very
  # verbose). The actual fix is `boot.consoleLogLevel = 4;` in
  # configuration.nix, which also fixes the post-boot `kernel.printk`
  # sysctl kernel.nix sets from the same option.
  boot.kernelParams = [
    "earlycon=uart8250,mmio32,0x02500000"
    "keep_bootcon"
    "clk_ignore_unused"
    "console=ttyAS0,115200"
    "console=tty1"
    "usbcore.autosuspend=-1"
    # Workaround for a known power-management bug in the vendor sunxi PCIe
    # RC driver (bsp/drivers/pcie/pcie-sunxi-rc.c): without this, NVMe
    # drives behind the M.2 PCIe slot have been reported (same A733/sun60iw2
    # BSP driver, Armbian forum thread on Cubie A7A/A7Z) to run extremely
    # hot and fail mid-init due to ASPM link-power-state transitions the
    # driver doesn't handle correctly. Disabling ASPM and capping NVMe's
    # power-state max latency to 0 avoids the driver ever attempting those
    # transitions. Added proactively alongside CONFIG_AW_PCIE_RC=y in
    # linux-defconfig-fragment.config rather than waiting to hit the bug.
    "pcie_aspm=off"
    "nvme_core.default_ps_max_latency_us=0"
    # Prints "calling %pS @ %i" / "initcall %pS returned ..." at KERN_DEBUG
    # level for every driver init/probe call. Was added to trace a
    # suspected boot hang (see configuration.nix's boot.consoleLogLevel
    # comment for the full writeup) that turned out to just be a very
    # slow (~315s) PHY link autonegotiation, not an actual hang - so this
    # never ended up being the diagnostic that solved it (initcall_debug
    # only covers kernel-internal probe/init calls, not the userspace-
    # triggered "ip link up" event where the real delay was). Kept enabled
    # per explicit user preference. Needs boot.consoleLogLevel>=8 in
    # configuration.nix to actually see the KERN_DEBUG output.
    "initcall_debug"
    # HANG #6 (fixed at the DTS level, see sun60i-a733-cubie-a7s.dts'
    # reg_cldo2 node comment): after the PCK600 power-domain fix
    # resolved the dwc3/husb311 EPROBE_DEFER hang, boot progressed all
    # the way through systemd/Ethernet bring-up and then hung ~30s
    # later at "axp8191-cldo2: disabling" - the mainline regulator
    # core's late "disable unused regulators" cleanup
    # (regulator_late_cleanup() in drivers/regulator/core.c) trying to
    # turn off the cldo2 PMIC rail (an orphaned hdmi0 supply, since
    # CONFIG_AW_DRM=n means hdmi0 never claims it) via a hanging I2C
    # write. NOTE: `regulator_ignore_unused` was tried first here as a
    # kernel cmdline fix but did NOT work - this kernel's
    # drivers/regulator/core.c (radxa/kernel@allwinner-aiot-linux-6.6)
    # predates that upstream feature entirely (no such __setup handler
    # exists in this version), so the param was silently a no-op. The
    # real fix is marking cldo2 `regulator-boot-on`/`regulator-always-on`
    # in the DTS (matching sibling cldo1/cldo3), which makes the
    # cleanup pass skip it before ever attempting the disable.
  ];

  hardware.deviceTree = {
    enable = true;
    filter = "sun60i-a733-cubie-a7s.dtb";
    # USB-C2 SuperSpeed TX without de-emphasis. With the default -3.5 dB a
    # g_ether link to an Allwinner A527 host (A-to-C cable) went U0 ->
    # Recovery -> SS.Inactive every 1-6 s and the host warm-reset it; with
    # none it holds under iperf3 (~590/870 Mbit/s). dwc3 ORs this into the
    # reset value (1), so the register ends up at 3 (reserved per PIPE);
    # measured to behave the same as 2.
    overlays = [{
      name = "cubie-a7s-usbc2-no-tx-deemphasis";
      dtsText = ''
        /dts-v1/;
        /plugin/;
        / {
          compatible = "allwinner,sun60i-a733";
          fragment@0 {
            target-path = "/soc@3000000/usbc2@12/xhci2-controller@6a00000";
            __overlay__ {
              snps,tx_de_emphasis_quirk;
              snps,tx_de_emphasis = /bits/ 8 <2>;
            };
          };
        };
      '';
    }];
  };

  # NixOS's default initrd module-closure computation pulls in a large
  # generic "installer" set of storage/RAID kernel modules (e.g. 3w-9xxx,
  # megaraid_sas, aacraid) so install media boots on arbitrary x86 hardware.
  # Our minimal headless A733 defconfig doesn't build these unused generic
  # modules, so `modprobe`'s dependency-closure check for them fails and
  # aborts the whole image build. None of this hardware exists on this
  # board, so disable pulling in the default module list entirely.
  boot.initrd.includeDefaultModules = false;
}
