{ lib, ... }:
{
  # Keep 12MB of RAM as the kernel's emergency reserve. khugepaged raises it to
  # 44-400MB for huge pages, which only leaves that RAM unused here. The larger
  # scale factor makes kswapd start early enough that apps rarely have to free
  # memory themselves. radrubble and chocomelt already default to ~6MB.
  # If "page allocation failure" shows up in dmesg, raise the scale factor first.
  boot.kernel.sysctl = {
    "vm.min_free_kbytes" = 12288;
    "vm.watermark_scale_factor" = lib.mkDefault 100;
  };
}
