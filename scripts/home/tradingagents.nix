{ pkgs, lib, config, ... }:

let
  # v0.7.1, the last Python release. 1.x is a rewrite that needs a Tauric API key for its data.
  rev = "c4544913a14ed3df5f1ed7b9e8483270ce20682a";
  installDir = "${config.home.homeDirectory}/.local/share/tradingagents";
in
{
  sops.secrets."tradingagents.env" = {};

  home.activation.tradingagents-setup = lib.hm.dag.entryAfter ["writeBoundary"] ''
    INSTALL_DIR="${installDir}"
    REV="${rev}"
    SENTINEL="$INSTALL_DIR/.nix-rev"

    # Only reinstall if rev changed or install is missing
    if [ ! -f "$SENTINEL" ] || [ "$(${pkgs.coreutils}/bin/cat "$SENTINEL")" != "$REV" ]; then
      echo "Setting up TradingAgents @ $REV..."

      # Clone or reset repo
      if [ -d "$INSTALL_DIR/src/.git" ]; then
        ${pkgs.git}/bin/git -C "$INSTALL_DIR/src" fetch --quiet origin
        ${pkgs.git}/bin/git -C "$INSTALL_DIR/src" reset --hard "$REV"
      else
        ${pkgs.coreutils}/bin/mkdir -p "$INSTALL_DIR"
        ${pkgs.git}/bin/git clone --quiet \
          https://github.com/TauricResearch/TradingAgents.git \
          "$INSTALL_DIR/src"
        ${pkgs.git}/bin/git -C "$INSTALL_DIR/src" checkout --quiet "$REV"
      fi

      # Create/recreate venv and install
      ${pkgs.uv}/bin/uv venv --python ${pkgs.python3}/bin/python3 \
        --clear \
        "$INSTALL_DIR/venv"
      ${pkgs.uv}/bin/uv pip install \
        --python "$INSTALL_DIR/venv/bin/python" \
        --no-cache \
        "$INSTALL_DIR/src"

      echo "$REV" > "$SENTINEL"
      echo "TradingAgents setup complete."
    fi
  '';

  home.packages = [
    (pkgs.writeShellScriptBin "tradingagents" ''
      set -a
      source ${config.sops.secrets."tradingagents.env".path}
      set +a
      export TRADINGAGENTS_LLM_BACKEND_URL="$ANTHROPIC_BASE_URL"
      export LD_LIBRARY_PATH=${pkgs.stdenv.cc.cc.lib}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
      exec "${installDir}/venv/bin/tradingagents" "$@"
    '')
  ];
}
