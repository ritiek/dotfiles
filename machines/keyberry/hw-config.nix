{ inputs, lib, pkgs, ... }:

{
  imports = [
    ./../zerostash/hw-config.nix
    inputs.nixos-hardware.nixosModules.raspberry-pi-4
    # Using this flake input, for some reason haves the kernel compile from source
    # which takes a loong time and isn't practical.
    # inputs.raspberry-pi-nix.nixosModules.raspberry-pi { raspberry-pi-nix.board = "bcm2711"; }
    inputs.pi400kb-nix.nixosModules.pi400kb
  ];

  boot.supportedFilesystems = [ "ntfs" ];
  boot.kernelModules = [
    "libcomposite"
    "cma=2048M"
    "i2c-dev"
    "spi-dev"
  ];

  hardware = {
    graphics.enable = true;
    # Leaves out the CM4 DTBs, these overlays don't apply to them.
    deviceTree.filter = "bcm2711-rpi-4*.dtb";
    # nixos-hardware moved raspberry-pi."4".fkms-3d and dwc2 to config.txt overlays, which
    # need useGenerationDeviceTree = false and its module managing the FIRMWARE partition.
    # These are the overlays the old options generated; drop them when moving to that.
    deviceTree.overlays = [{
      name = "rpi4-vc4-fkms-v3d-overlay";
      dtsText = ''
        /dts-v1/;
        /plugin/;

        / {
          compatible = "brcm,bcm2711";

          fragment@1 {
            target = <&fb>;
            __overlay__ {
              status = "disabled";
            };
          };

          fragment@2 {
            target = <&firmwarekms>;
            __overlay__ {
              status = "okay";
            };
          };

          fragment@3 {
            target = <&v3d>;
            __overlay__ {
              status = "okay";
            };
          };

          fragment@4 {
            target = <&vc4>;
            __overlay__ {
              status = "okay";
            };
          };
        };
      '';
    }
    {
      # USB OTG gadget for pi400kb.
      name = "dwc2-overlay";
      dtsText = ''
        /dts-v1/;
        /plugin/;

        / {
          compatible = "brcm,bcm2711";

          fragment@0 {
            target = <&usb>;
            #address-cells = <0x01>;
            #size-cells = <0x01>;

            __overlay__ {
              compatible = "brcm,bcm2835-usb";
              dr_mode = "otg";
              g-np-tx-fifo-size = <0x20>;
              g-rx-fifo-size = <0x22e>;
              g-tx-fifo-size = <0x200 0x200 0x200 0x200 0x200 0x100 0x100>;
              status = "okay";
              phandle = <0x01>;
            };
          };
        };
      '';
    }
    {
      # The firmware normally fills in bt_pins; booting the DTB directly leaves
      # CTS/RTS (GPIO30/31) unmuxed, so the BT UART never gets an answer.
      name = "bt-ctsrts-overlay";
      dtsText = ''
        /dts-v1/;
        /plugin/;

        / {
          compatible = "brcm,bcm2711";

          fragment@0 {
            target = <&bt_pins>;
            __overlay__ {
              brcm,pins = <30 31>;
              brcm,function = <7>;
              brcm,pull = <2 0>;
            };
          };
        };
      '';
    }];
    bluetooth.enable = true;
  };
}
