# Build fixes for the armv6l (Pi Zero W) cross builds. Only packages that run on
# armv6l change, so build tools still come from the binary cache.
final: prev:
let
  inherit (prev) lib;
  onArmv6l = fixed: pkg: if prev.stdenv.hostPlatform.parsed.cpu.name == "armv6l" then fixed else pkg;
in
{
  # clang 23 uses ARM float assembly with ARMv7 instructions (bfc, movw, mls) on any
  # armhf target. Use the C versions, drop once compiler-rt checks for ARMv6 itself.
  llvmPackages_23 = onArmv6l (prev.llvmPackages_23.overrideScope (_: llvmPrev: {
    compiler-rt-libc = llvmPrev.compiler-rt-libc.overrideAttrs (old: {
      cmakeFlags = old.cmakeFlags ++ [ (lib.cmakeBool "COMPILER_RT_ARM_OPTIMIZED_FP" false) ];
    });
  })) prev.llvmPackages_23;

  # Its 32-bit ARM assembly needs ARMv7 with NEON. Use the C versions, drop once
  # leancrypto (or nixpkgs) stops enabling it on ARMv6.
  leancrypto = onArmv6l (prev.leancrypto.overrideAttrs (old: {
    mesonFlags = old.mesonFlags ++ [ (lib.mesonBool "disable-asm" true) ];
  })) prev.leancrypto;

  # The bundled gnulib calls close() without including unistd.h. Fixed in gnulib
  # master, drop once a nano release after 9.4 bundles that.
  nano = onArmv6l (prev.nano.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace lib/open.c \
        --replace-fail '#include <sys/stat.h>' '#include <sys/stat.h>
      #include <unistd.h>'
    '';
  })) prev.nano;
}
