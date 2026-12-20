{ ... }:
{
  # Apply our upload-compression patch to both the client and server.
  # Cargo.lock is left untouched; all added dependencies are already vendored
  # and cargo updates the lock offline during the build.
  nixpkgs.overlays = [ (import ./attic-patched-overlay.nix) ];
}
