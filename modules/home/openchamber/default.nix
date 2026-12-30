# OpenChamber, with the keys and settings of our OpenCode TUI (see modules/home/opencode).
{ config, hostName, inputs, lib, pkgs, ... }:
let
  host = lib.removeSuffix "-usb" hostName;
  connections = import ./connections.nix { hostName = host; inherit lib pkgs; };
  # Other machines can connect to the app here, like to ./server.nix elsewhere. Its server keeps
  # running when the app is closed, but only starts with it.
  reachable = hostName == "mishy";

  # Adds what the OpenCode TUI has and OpenChamber lacks: Ctrl+X E edits the prompt in $EDITOR in a
  # Ghostty window (Shift+E: in the built-in editor), Ctrl+X A/U/R/C/Y/T, the terminal's editing
  # keys, PageUp/PageDown from the prompt, Alt+1-9, reopening tabs and unread tabs. Also: Ctrl+X still
  # cuts a selection, every opened session keeps a tab, and closing one takes it out of In work.
  patched = pkg: pkg.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./prompt-editor.patch ];
  });
  openchamber = inputs.openchamber.packages.${pkgs.stdenv.hostPlatform.system}.openchamber-desktop;

  # "mod" is Ctrl. An id removed from here keeps its key until it's reset in the app.
  shortcuts = {
    open_model_selector = "mod+x m";
    new_chat = "mod+x n";
    open_session_list = "mod+x l";
    toggle_sidebar = "mod+x b";
    open_timeline_dialog = "mod+x g";
    close_session_tab = "mod+x w";
    cycle_thinking_variant = "mod+t";
    background_session_work = "mod+b";
    rename_current_session = "mod+r";
    switch_session_next = "alt+j";
    switch_session_previous = "alt+k";
    next_unread_session = "alt+shift+arrowdown";
    previous_unread_session = "alt+shift+arrowup";
    reopen_session_tab = "mod+shift+t";
    # Niri takes the default Ctrl+] for the emoji picker.
    session_history_back = "alt+[";
    session_history_forward = "alt+]";
    cycle_favorite_model_forward = "f2";
    cycle_favorite_model_backward = "shift+f2";
  };
  # What differs from OpenChamber's defaults. These win at every rebuild, so changing one of them
  # in the app only lasts until the next; everything else is still changed and saved in the app.
  preferences = {
    sessionTabsEnabled = true;
    darkThemeId = "cursor-dark";
    fileEditorKeymap = "vim";
    chatWidth = "full";

    enterToSend = true;
    enterToSendConfigured = true;
    followUpBehavior = "steer";
    keepModelOnAgentSwitch = true;
    selectionQuickReplies = [ { icon = "thumb-up"; prompt = "Sounds good"; } ];

    collapsibleThinkingBlocks = false;
    expandReasoningWhileStreaming = true;
    expandAllSteps = true;
    keepStepNotes = true;
    showTurnChangedFiles = true;

    nativeNotificationsEnabled = true;
    notificationMode = "always";
    imageExportTarget = "both";
    usageSelectedModels.claude = [ "Fable" ];

    stickyUserHeader = false;
    allowPromptingSubagentSessions = true;
    showOpenCodeUpdateNotifications = false;
    sessionTabsPerWorkspace = false;
  };
  settings = {
    permissionDefaultMode = "auto";
    agentNotifyToolEnabled = true;
    agentTerminalToolEnabled = true;
    agentWorkflowToolEnabled = true;
    agentWorkflowAutoApprove = true;
    desktopMinimizeToTrayEnabled = true;
    # Updates come from the flake.
    desktopAutoUpdateEnabled = false;
    # Its own OpenCode, as the shared service gets none of OpenChamber's agent tools.
    useGlobalOpenCodeService = false;
  } // lib.optionalAttrs reachable {
    desktopLanAccessEnabled = true;
    desktopLocalPort = 3050;
  };
in
{
  sops.secrets = lib.genAttrs
    ([ "openchamber.client_token" ] ++ lib.optional reachable "openchamber.ui_password")
    (_: { sopsFile = ./../../../machines/${host}/home/${config.home.username}/openchamber/secrets.yaml; });

  home.packages = [
    (patched (openchamber.override {
      openchamberCore = patched openchamber.openchamberCore;
      # Our wrapped opencode, which exports the API keys.
      opencodeCli = config.programs.opencode.package;
    }))
  ];

  # OpenChamber also writes these files, so merge into them instead of symlinking. It creates them
  # on its first start, so a new machine gets these on the rebuild after that.
  # Secrets added by the same switch only exist once reloadSystemd has restarted sops-nix.
  home.activation.openchamber-settings = lib.hm.dag.entryAfter [ "writeBoundary" "reloadSystemd" ] (''
    merge() {
      f="${config.home.homeDirectory}/.config/openchamber/$1"
      shift
      [ -s "$f" ] || return 0
      tmp=$(mktemp "$f.XXXXXX")
      ${pkgs.jq}/bin/jq "$@" "$f" > "$tmp" && mv -f "$tmp" "$f"
      rm -f "$tmp"
    }
    merge settings.json --argjson settings ${lib.escapeShellArg (builtins.toJSON settings)} '. + $settings'
    # Replacing the whole entry also drops the per-device value the app saves for some of them.
    merge preferences.json --argjson now "$(date +%s%3N)" \
      --argjson shortcuts ${lib.escapeShellArg (builtins.toJSON shortcuts)} \
      --argjson preferences ${lib.escapeShellArg (builtins.toJSON preferences)} '
        (.fields.shortcutOverrides.value // {}) as $old
        | reduce ($preferences + {shortcutOverrides: ($old + $shortcuts)} | to_entries[]) as $e (.;
            if (.fields[$e.key] | del(.updatedAt)) == {value: $e.value} then .
            else .fields[$e.key] = {value: $e.value, updatedAt: $now} end)
      '
    ${connections.connect config.sops.secrets."openchamber.client_token".path}
  '' + lib.optionalString reachable ''
    password=${config.sops.secrets."openchamber.ui_password".path}
    [ ! -r "$password" ] || merge settings.json --rawfile password "$password" '.desktopUiPassword = ($password | rtrimstr("\n"))'
    ${connections.accept}
  '');
}
