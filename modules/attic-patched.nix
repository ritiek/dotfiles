{ ... }:
{
  # Apply our upload-compression patch to both the client and server.
  # Cargo.lock is left untouched; all added dependencies are already vendored
  # and cargo updates the lock offline during the build.
  nixpkgs.overlays = [
    (final: prev:
      let
        # builtins.toFile keeps the patch store path stable across dotfiles
        # commits, so unrelated rebuilds don't recompile attic from scratch.
        patch = builtins.toFile "attic-upload-compression.patch"
          (builtins.readFile ../patches/attic-upload-compression.patch);
        apply = pkg: pkg.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ patch ];
          # The client now links libzstd for upload compression.
          buildInputs = (old.buildInputs or [ ]) ++ [ prev.zstd ];
        });
      in {
        # attic-server is built from attic-client (overridden crates), so it
        # picks up the patched client package automatically.
        attic-client = apply prev.attic-client;
      })
  ];
}
