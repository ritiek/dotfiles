# codegraph on Node 24: it exits at startup on Node 25 and newer, as their WASM compiler crashes
# it while indexing, and nixpkgs' default is now 26. Drop this once its package.json allows 26.
{ inputs, pkgs }:
inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codegraph.override {
  buildNpmPackage = pkgs.buildNpmPackage.override { nodejs = pkgs.nodejs_24; };
}
