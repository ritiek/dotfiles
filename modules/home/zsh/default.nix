{ pkgs, config, osConfig, lib, ... }:
let
  ssh-to-age-pq = pkgs.callPackage ../../ssh-to-age-pq { };
in
{
  programs.zsh = {
    enable = true;
    profileExtra = ''
        [[ "$DISPLAY" == localhost:* ]] || export WAYLAND_DISPLAY=${lib.attrByPath ["environment" "sessionVariables" "WAYLAND_DISPLAY"] "" osConfig}
        # eval $(keychain --eval --quiet --noask)
    '';
    initContent = ''
        source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh

        # This isn't needed if programs.fzf.enableZshIntegration is set to true.
        # if [ -n "$\{commands[fzf-share]}" ]; then
        #   source "$(fzf-share)/key-bindings.zsh"
        #   source "$(fzf-share)/completion.zsh"
        # fi

        # Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
        # Initialization code that may require console input (password prompts, [y/n]
        # confirmations, etc.) must go above this block; everything else may go below.
        if [[ -r "$HOME/.cache/p10k-instant-prompt-$USER.zsh" ]]; then
          source "$HOME/.cache/p10k-instant-prompt-$USER.zsh"
        fi

        source $HOME/.p10k.zsh
        source $HOME/.zprofile

        # Space prefix to suppress history
        setopt HIST_IGNORE_SPACE

        # Refresh commands-cache for tab-completion
        zstyle ":completion:*:commands" rehash 1

        # Set your own notification threshold
        bgnotify_threshold=7

        function bgnotify_formatted {
          ## $1=exit_status, $2=command, $3=elapsed_time
          [ $1 -eq 0 ] && title="Succeeded" || title="Failed"
          bgnotify "$title in $3s" "$2";
        }

        # Mirror a remote-adb-connected device's screen locally via scrcpy, by
        # tunneling the remote adb server (5037) and scrcpy's own data port
        # (27183) over SSH. Usage: scrcpy-opengl-from <hostname>
        function scrcpy-opengl-from {
          local host="$1"
          if [[ -z "$host" ]]; then
            echo "Usage: scrcpy-opengl-from <hostname>" >&2
            return 1
          fi

          local tunnel_spec="5038:127.0.0.1:5037 -L 27183:127.0.0.1:27183 $host"
          ssh -f -N -L 5038:127.0.0.1:5037 -L 27183:127.0.0.1:27183 "$host"
          ADB_SERVER_SOCKET=tcp:127.0.0.1:5038 scrcpy --render-driver=opengl --mouse=sdk --keyboard=sdk --max-size=960 --force-adb-forward
          pkill -f "$tunnel_spec"
        }

        # Proxy through 3proxy (port 8090) on the full hostname in $UPSTREAM_3PROXY
        # (e.g. host.tailnet.ts.net), for both `export UPSTREAM_3PROXY=<host>` and
        # one-shot `UPSTREAM_3PROXY=<host> cmd`. Every 3proxy host shares one password,
        # read from this machine's own sops secret.
        function _proxy_url {
          local line
          line=$(head -n1 /run/secrets/3proxy.users) || return 1
          # shortcut: assumes the password has no URL-special chars, percent-encode if that changes.
          print -r -- "http://''${line%%:*}:''${line#*:CL:}@$1:8090"
        }
        function _proxy_set {
          local url
          unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy
          [[ -n "$1" ]] || return 0
          url=$(_proxy_url "$1") || { echo "3proxy: no creds from $1" >&2; return 1; }
          export HTTP_PROXY=$url HTTPS_PROXY=$url http_proxy=$url https_proxy=$url
          export NO_PROXY="127.0.0.1,localhost,::1" no_proxy="127.0.0.1,localhost,::1"
        }
        typeset -g _proxy_last=""
        typeset -ga _proxy_shims
        function _proxy_precmd {
          (( $#_proxy_shims )) && unfunction $_proxy_shims 2>/dev/null
          _proxy_shims=()
          # Only touch the proxy vars when $UPSTREAM_3PROXY changes, so manual ones survive.
          [[ "$UPSTREAM_3PROXY" == "$_proxy_last" ]] && return
          _proxy_last=$UPSTREAM_3PROXY
          _proxy_set "$UPSTREAM_3PROXY"
        }
        function _proxy_run {
          if (( ''${+UPSTREAM_3PROXY} )); then
            local -x HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy
            # Refuse to run unproxied when the proxy was asked for.
            _proxy_set "$UPSTREAM_3PROXY" || return 1
          fi
          command "$@"
        }
        # For one-shot `UPSTREAM_3PROXY=... cmd` (anywhere in the line), shadow
        # cmd with a function calling _proxy_run until the next prompt. Functions
        # are resolved at run time and see the temporary UPSTREAM_3PROXY, so the
        # shell still expands the value exactly once. $3 is the line with aliases
        # expanded.
        zmodload zsh/parameter
        function _proxy_preexec {
          local w start=1 has=0
          for w in ''${(z)3}; do
            case $w in
              ';'|'&&'|'||'|'|'|'|&'|'&'|'&!'|'&|'|'('|'{') start=1 has=0; continue ;;
            esac
            (( start )) || continue
            case $w in
              '!'|if|elif|then|else|while|until|do|time) ;;
              UPSTREAM_3PROXY=*) has=1 ;;
              [[:alpha:]_]*=*) ;;
              *)
                start=0
                w=''${(Q)w}
                # shortcut: only external commands are wrapped, not functions or builtins.
                if (( has )) && [[ "$(whence -w -- $w)" == *': command' ]]; then
                  _proxy_shims+=($w)
                  functions[$w]="_proxy_run ''${(q)w} \"\$@\""
                fi ;;
            esac
          done
        }
        autoload -Uz add-zsh-hook
        add-zsh-hook precmd _proxy_precmd
        add-zsh-hook preexec _proxy_preexec

        # Route the opencode background service through 3proxy on <host>:8090.
        # Usage: opencode-via <host>.<tailnet>.ts.net   (restarts the service)
        function opencode-via {
          local host=$1 url v
          [[ -n $host ]] || { echo "Usage: opencode-via <host>.<tailnet>.ts.net" >&2; return 1; }
          url=$(_proxy_url "$host") || return 1
          curl -sf --max-time 10 -x "$url" https://ifconfig.me >/dev/null \
            || { echo "proxy on $host not working" >&2; return 1; }
          # Child tools differ on case (curl/wget only read lowercase http_proxy).
          for v in HTTP_PROXY HTTPS_PROXY http_proxy https_proxy; do
            opencode service set env $v "$url" || return 1
          done
          # The host's own domain (its tailnet) stays direct, e.g. tailnet MCP servers.
          for v in NO_PROXY no_proxy; do
            opencode service set env $v "localhost,127.0.0.1,::1,.''${host#*.}" || return 1
          done
          # restart, not start: open TUIs may respawn the service with their stale cached env.
          opencode service restart
        }

        # Route the opencode background service directly, without any proxy.
        function opencode-via-none {
          local v
          # No error check: a var that was never set is already what we want.
          for v in HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy; do
            opencode service unset env $v
          done
          # restart, not start: open TUIs may respawn the service with their stale cached env.
          opencode service restart
        }

        # Allow symlinks
        ZSH_DISABLE_COMPFIX=true

        # ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=59'

        # Make Enter key on the numpad work as Return key
        bindkey '^[OM' accept-line

        bindkey '^[[Z' reverse-menu-complete
        # Navigate to previous selection with shift+tab
        # when using tab completition for navigation

        # Enable Vi bindings
        bindkey -v

        # zsh-autosuggetsions maps
        bindkey '^_' autosuggest-accept
        bindkey '^K' autosuggest-execute

        # Bind Ctrl+Enter specifically for vi insert mode
        bindkey -M viins '^J' autosuggest-execute
        # Ghostty sends Ctrl+Enter as CSI sequence: ^[[27;5;13~ (ESC + [27;5;13~)
        bindkey -M viins '^[[27;5;13~' autosuggest-execute
        bindkey -M viins '^[[13;5u' autosuggest-execute  # Kitty protocol

        # Reverse search like in Bash
        # bindkey '^R' history-incremental-search-backward
        # bindkey '^S' history-incremental-search-forward

        # Commented out to allow fzf's fuzzy Ctrl+R history search
        # bindkey '^R' history-incremental-pattern-search-backward
        # bindkey '^S' history-incremental-pattern-search-forward

        bindkey '^S' history-incremental-pattern-search-backward

        autoload edit-command-line
        zle -N edit-command-line
        bindkey -M vicmd ' ' edit-command-line
        bindkey "^?" backward-delete-char

        # Custom Ctrl+R widget - Enter selects only, Ctrl-/ selects and executes
        # fzf-history-execute-widget() {
        #   local output
        #   local selected
        #   local key
        #   setopt localoptions noglobsubst noposixbuiltins pipefail no_aliases noglob nobash_rematch 2> /dev/null
        #   output="$(fc -rl 1 | awk '{ cmd=$0; sub(/^[ \t]*[0-9]+\**[ \t]+/, "", cmd); if (!seen[cmd]++) print $0 }' |
        #     fzf --info=hidden --height=30% -n2..,.. --scheme=history --wrap-sign '\t↳ ' --highlight-line +m --exit-0 --expect=ctrl-/ --bind=ctrl-r:up,ctrl-s:down)"
        #   local ret=$?
        #   if [ $ret -eq 0 ] && [ -n "$output" ]; then
        #     key=$(echo "$output" | head -n1)
        #     selected=$(echo "$output" | tail -n +2)
        #     if [ -n "$selected" ]; then
        #       if [[ $(awk '{print $1; exit}' <<< "$selected") =~ ^[1-9][0-9]* ]]; then
        #         zle vi-fetch-history -n $MATCH
        #       else
        #         LBUFFER="$selected"
        #       fi
        #       if [[ "$key" != "ctrl-/" ]]; then
        #         zle accept-line
        #       fi
        #     fi
        #   fi
        #   zle reset-prompt
        #   return $ret
        # }
        # zle -N fzf-history-execute-widget
        # bindkey -M viins '^R' fzf-history-execute-widget
        # bindkey -M vicmd '^R' fzf-history-execute-widget

        ${pkgs.any-nix-shell}/bin/any-nix-shell zsh --info-right | source /dev/stdin
      '';
      envExtra = ''
        # Under `ssh -X/-Y`, these make apps ignore the forwarded display (Spotify's
        # wrapper even unsets DISPLAY). `ssh host cmd` reads no other user file.
        if [[ "$DISPLAY" == localhost:* ]]; then
          unset WAYLAND_DISPLAY NIXOS_OZONE_WL
        fi

        # the default umask is set in /etc/profile; for setting the umask
        # for ssh logins, install and configure the libpam-umask package.
        #umask 022

        # export EDITOR="nvim"
        # This messes up Neovim config on NixOS, so commenting it out:
        # export VIM="$HOME/.config/nvim"
        # export VIMRUNTIME="/usr/share/nvim/runtime"

        # Required by Opencode.
        export COLORTERM=truecolor

        export BROWSER="zen-beta"
        export LESS="--mouse --wheel-lines=3 -r"
        export LESSOPEN="|$HOME/.lessfilter %s"

        # FZF options: hide progress counter
        export FZF_DEFAULT_OPTS='--info=hidden --height=30%'
        FZF_DEFAULT_OPTS='--info=hidden --height=30% --bind=ctrl-/:accept'
        # FZF_CTRL_R_OPTS='--bind=enter:accept'
        # Reduce lag when switching between Normal and Insert mode with Vi
        # bindings in zsh
        export KEYTIMEOUT=1

        export OPENCV_LOG_LEVEL=ERROR

        export SDKMAN_DIR="$HOME/.sdkman"
        [[ -s "$HOME/.sdkman/bin/sdkman-init.sh" ]] && source "$HOME/.sdkman/bin/sdkman-init.sh"

        # export JAVA_OPTS="-XX:+IgnoreUnrecognizedVMOptions --add-modules java.se.ee"
        export GOPATH="$HOME/go"

        # export POWERLINE_BASH_CONTINUATION=1
        # export POWERLINE_BASH_SELECT=1

        export ESPIDF=/opt/esp-idf

        # export PYENV_ROOT="$HOME/.pyenv"
        # command -v pyenv >/dev/null || export PATH="$PYENV_ROOT/bin:$PATH"
        # eval "$(pyenv init -)"

        # set PATH so it includes user's private bin directories
        PATH="$HOME/bin:$HOME/.local/bin:$PATH"
        PATH="$HOME/go/bin:$PATH"
        PATH="$HOME/.cabal/bin:$PATH"
        PATH="$HOME/.rbenv/bin:$PATH"
        PATH="$HOME/.rbenv/plugins/ruby-build/bin:$PATH"
        PATH="$HOME/.rbenv/bin:$PATH"
        PATH="$HOME/bin:$PATH"
        PATH="$HOME/.local/bin:$PATH"
        PATH="$HOME/bin/gyb:$PATH"
        PATH="$HOME/.cargo/bin:$PATH"
        PATH="$HOME/Android/flutter/bin:$PATH"
        PATH="$HOME/.gem/ruby/2.5.0/bin:$PATH"
        PATH="/snap/bin:$PATH"
        export PATH

        if [ -n "$SSH_CONNECTION" ] && [ -z "$DISPLAY" ]; then
          export XAUTHORITY="$(ls "/run/user/$(id -u)/.mutter-Xwaylandauth*" 2>/dev/null | head -1)"
        fi

        export SOPS_AGE_KEY_CMD="${lib.getExe ssh-to-age-pq} ${config.home.homeDirectory}/.ssh/sops.id_mldsa44_ed25519"

        # Make Tab use fzf fuzzy completion instead of needing **
        export FZF_COMPLETION_TRIGGER="**"
    '';
    shellAliases = {
      # Check if xclip is even being used in hyprland
      # xclip = "xclip -selection clipboard";
      cp = "cp --reflink=auto --sparse=always";
      a = "shpool attach";
      chafa = "chafa --format=kitty";
      mpv-kitty = "mpv --profile=sw-fast --vo=kitty --vo-kitty-use-shm=yes --really-quiet";
      scrcpy-opengl = "scrcpy --render-driver=opengl --mouse=sdk --keyboard=sdk --max-size=960";
      scanimage-lide-100 = "scanimage --mode Color --resolution 300";

      # $ ffmpeg-intel-hw-accel -i Big_Buck_Bunny_1080_10s_5MB.mp4 -c:v hevc_qsv output_qsv.mp4
      # $ ffmpeg-intel-hw-accel -i Big_Buck_Bunny_1080_10s_5MB.mp4 -vf 'format=nv12,hwupload' -c:v h264_vaapi output_h264.mp4
      ffmpeg-intel-hw-accel = "LIBVA_DRIVER_NAME=iHD ffmpeg -hwaccel vaapi -vaapi_device /dev/dri/renderD128";

      sops-ssh = "SOPS_AGE_KEY_CMD='ssh-to-age-pq /etc/ssh/ssh_host_mldsa44_ed25519_key' sops";
      sops-ssh-home = "SOPS_AGE_KEY_CMD='ssh-to-age-pq ${config.home.homeDirectory}/.ssh/sops.id_mldsa44_ed25519' sops";
      sops-fido2-hmac = "SOPS_AGE_KEY_CMD='age-plugin-fido2-hmac -m' sops";

      # Eval these in your shell manually, e.g: eval $(ssh-auth-sock)
      ssh-auth-sock = "echo export SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent";
      gpg-auth-sock = "echo export SSH_AUTH_SOCK=$(gpgconf --list-dirs agent-ssh-socket)";
      "discordchatexporter-cli@env" = "discordchatexporter-cli export --media --reuse-media --markdown false --format Json --output . --channel";
    } // lib.optionalAttrs config.programs.zoxide.enable { cd = "z"; };
    localVariables = {
      SSH_AUTH_SOCK = (
        if config.services.gpg-agent.enableSshSupport then
          "$(gpgconf --list-dirs agent-ssh-socket)"
        else
          "$SSH_AUTH_SOCK"
      );
    };
    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
      # XXX: Commenting this out as it looks to have problems with
      # using p10k-config.zsh through symlink. So, using `home.file`
      # to setup the config later in this file.
      # {
      #   name = "powerlevel10k-config";
      #   # File path is $src + $file
      #   # src = ../../../chezmoi;
      #   # file = "dot_p10k.zsh";
      #   # src = ./.;
      #   # file = "p10k-config.zsh";
      #
      #   # src = ./p10k-config;
      #   # file = "p10k-config.zsh";
      #
      #   src = ./p10k-config;
      #   file = "p10k-config.zsh";
      # }
    ];
    autosuggestion.enable = true;
    enableCompletion = true;
    enableVteIntegration = true;
    autocd = true;
    history = {
      save = 10000;
      size = 10000;
      expireDuplicatesFirst = true;
      extended = true;
    };
    # defaultKeymap = "emacs";
    oh-my-zsh = {
      enable = true;
      plugins = [
        # "git"
        "bgnotify"
        "colored-man-pages"
        "command-not-found"
        "tailscale"
	# Commenting out as it break Ctrl+C to clear command in some scenarios.
        # "history-substring-search"
      ];
    };
    syntaxHighlighting = {
      enable = true;
      styles = {
        path = "fg=cyan";
        path_prefix = "fg=magenta";
      };
      highlighters = [
        "main"
        "brackets"
      ];
    };
  };

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    # Atuin owns Ctrl-R.
    historyWidget.command = "";
  };

  programs.atuin = {
    # NOTE: In case of decryption key issues, running the following should fix things:
    # Ref: https://github.com/atuinsh/atuin/issues/2096#issuecomment-2154989475
    # atuin store purge
    # atuin store verify
    # atuin store push --force
    # atuin store pull --force
    # atuin store rebuild history
    # atuin sync
    enable = true;
    enableZshIntegration = true;
    daemon.enable = true;
    flags = [
      "--disable-up-arrow"
    ];
    settings = {
      sync.records = true;
      sync_address = "http://pilab.lion-zebra.ts.net:7235";
      sync_frequency = 0;
      auto_sync = true;
      filter_mode = "host";
      # filter_mode_shell_up_key_binding = "session";
      filter_mode_shell_up_key_binding = "host";
      inline_height = 6;
      style = "compact";
      enter_accept = true;
      show_tabs = false;
      max_preview_height = 40;
      secrets_filter = false;
    };
  };

  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  home.file = {
    p10k-config = {
      source = ./p10k-config/p10k-config.zsh;
      target = "${config.home.homeDirectory}/.p10k.zsh";
    };
  };
}
