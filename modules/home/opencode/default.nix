{ osConfig, config, pkgs, inputs, lib, hostName, ... }:
let
  mcp-servers-nix = inputs.mcp-servers-nix.packages.${pkgs.stdenv.hostPlatform.system};
  isNiriEnabled = builtins.any (pkg: pkg.pname or "" == "niri") config.home.packages;
  isWayland = (lib.attrByPath ["environment" "sessionVariables" "WAYLAND_DISPLAY"] "" osConfig) != "";

  playwright = import ./playwright.nix { inherit config pkgs inputs hostName; };

  secretsFile =
    if hostName == "mishy-usb"
    then ./../../../machines/mishy/home/${config.home.username}/secrets.yaml
    else ./../../../machines/${hostName}/home/${config.home.username}/secrets.yaml;
  secretsContent = builtins.readFile secretsFile;
  hasZaiApiKey = lib.strings.hasInfix "z_ai_api.key:" secretsContent;
  # Machines with this key register the `clawsiecats` provider (OpenCode's free models
  # through the ocfree middleman, machines/clawsiecats/services/ocfree) on activation.
  hasOcfreeKey = lib.strings.hasInfix "ocfree.key:" secretsContent;
  # OpenCode Console key for the built-in `opencode` provider's free models.
  # Separate from OPENCODE_API_KEY (the Go key) so both keep working.
  hasFreeKey = lib.strings.hasInfix "opencode_free.key:" secretsContent;
  # Bifrost virtual key for the gateway on pilab (machines/pilab/compose/bifrost).
  hasBifrostKey = lib.strings.hasInfix "bifrost_vk.key:" secretsContent;
  # The laptops go through a local proxy (modules/bifrost-failover.nix) that falls back
  # to the public clawsiecats vhost when off-tailnet.
  bifrostURL =
    if builtins.elem hostName [ "mishy" "airbook" ]
    then "http://127.0.0.1:3639"
    else "http://pilab.lion-zebra.ts.net:3639";

  searxDomain = "clawsiecats.omg.lol";

  # Machines that use baseline bun and cannot build context7-mcp due to FOD
  baseline-bun-machines = [ "rig" ];

  # Cloud CDP proxy: tunnels nodriver's local CDP connections to Lightpanda cloud.
  # Real Chrome backend -- no lightpanda CDP quirk workarounds needed.
  # SearXNG is accessed directly by MCP code over HTTP (Tailscale), not through this proxy.
  cloud-cdp-proxy-py = pkgs.writeText "cloud-cdp-proxy.py" (builtins.readFile ../cloud-cdp-proxy.py);
  cloud-cdp-proxy-env = pkgs.python3.withPackages (ps: [ ps.websockets ]);
  # Named "chromium" so nodriver's find_chrome_executable() finds it in PATH.
  cloud-cdp-wrapper = pkgs.writeShellScriptBin "chromium" ''
    TOKEN=$(${pkgs.coreutils}/bin/cat ${config.sops.secrets."lightpanda_cdp.token".path})
    export CLOUD_CDP_WSS="wss://euwest.cloud.lightpanda.io/ws?token=$TOKEN&browser=chrome"
    exec ${cloud-cdp-proxy-env}/bin/python3 ${cloud-cdp-proxy-py} "$@"
  '';

  open-design-mcp = pkgs.callPackage ./open-design-mcp.nix { };
  codegraph = import ../codegraph.nix { inherit inputs pkgs; };

  # Shared clawsiecats login — used by both home.activation (interactive hm switch)
  # and systemd --user service (boot: runs after sops-nix.service decrypts secrets).
  # The guard prevents failure at boot when sops-nix secrets aren't decrypted yet.
  # OpenCode Go needs nothing here: it reads OPENCODE_API_KEY (envSecrets).
  opencode-auth-generator = pkgs.writeShellScript "opencode-auth-generator" ''
    set -euo pipefail

    KEY_FILE=${config.sops.secrets."ocfree.key".path}
    if [ ! -f "$KEY_FILE" ]; then
      echo "opencode-auth: sops secrets not yet decrypted by sops-nix, skipping"
      exit 0
    fi

    # Register the clawsiecats provider. OpenCode reads its well-known manifest, stores
    # the key, and from then on fetches the provider (live free models) on every start.
    # Only re-run when the key changes; a failed login (e.g. offline) retries next time.
    MARK="${config.xdg.stateHome}/opencode/clawsiecats-key.sha256"
    SUM=$(${pkgs.coreutils}/bin/sha256sum < "$KEY_FILE" | ${pkgs.coreutils}/bin/cut -d' ' -f1)
    if [ "$(${pkgs.coreutils}/bin/cat "$MARK" 2>/dev/null || true)" != "$SUM" ]; then
      # An empty config dir: the login needs the provider, not plugins or MCP servers.
      CFG=$(${pkgs.coreutils}/bin/mktemp -d)
      if (cd "$CFG" && XDG_CONFIG_HOME="$CFG" CLAWSIECATS_API_KEY=$(${pkgs.coreutils}/bin/cat "$KEY_FILE") \
          ${pkgs.coreutils}/bin/timeout 180 ${config.programs.opencode.package}/bin/opencode \
          auth login https://models.clawsiecats.omg.lol --method login --standalone < /dev/null); then
        ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname "$MARK")"
        echo "$SUM" > "$MARK"
      else
        echo "opencode-auth: clawsiecats login failed, retrying on the next activation"
      fi
      ${pkgs.coreutils}/bin/rm -rf "$CFG"
    fi
  '';

  # REA (github:morluto/rea). The npm tarball bundles its deps and the skill.
  rea = pkgs.fetchzip {
    url = "https://registry.npmjs.org/rea-agents/-/rea-agents-7.2.0.tgz";
    hash = "sha256-jM8eSQJimQe/qfPbtZNitdHH8UywThJ/94n8xu4p3Ig=";
  };

  # OpenCode Browse: drives the running Zen through its extension (modules/home/zen-browser.nix,
  # bump both together). Pair once per machine with `browse firefox --webext --no-open`.
  hasZen = config.programs.zen-browser.enable or false;
  browse = let
    version = "0.5.5";
    # The musl builds are static, so they run on NixOS unpatched.
    dist = {
      x86_64-linux = { arch = "x64"; hash = "sha256-Mj4sseDVk+ofArQvhYsFYkPqjO9+DqYdK84kQogyKdQ="; };
      aarch64-linux = { arch = "arm64"; hash = "sha256-XiZEeI4QIzccWNw+OHlguIuGkj1CRHstaHj+BphqFo0="; };
    }.${pkgs.stdenv.hostPlatform.system};
    src = pkgs.fetchzip {
      url = "https://registry.npmjs.org/@opencode/browse-linux-${dist.arch}-musl/-/browse-linux-${dist.arch}-musl-${version}.tgz";
      inherit (dist) hash;
    };
  in pkgs.runCommand "opencode-browse-${version}" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    makeWrapper ${src}/bin/browse $out/bin/browse --set OPENCODE_BROWSER_AUTO_UPDATE off
  '';

  # opencode-models-discovery, patched to register decision models as such (it lists every
  # model as chat, which the classify tool can't use) and to take its settings from the plugin
  # options: OpenCode sends unknown provider options along with a decision, which OpenAI rejects.
  models-discovery = pkgs.applyPatches {
    name = "opencode-models-discovery-2.7.0";
    src = pkgs.fetchzip {
      url = "https://registry.npmjs.org/opencode-models-discovery/-/opencode-models-discovery-2.7.0.tgz";
      hash = "sha256-9xkVuMmmc/YYCxfYyQz9G8Zkd+Y0QZB0DVdcoC7dqzE=";
    };
    postPatch = ''
      substituteInPlace dist/runtime.js --replace-fail \
        'parseProviderDiscoveryOptions(options2)' \
        'parseProviderDiscoveryOptions(ctx.options?.[entry.id])' --replace-fail \
        '  if (hasReasoning(resultDraft)) {' \
        '  if (resultDraft.raw.architecture?.output_modalities?.includes("decision")) {
          mapped.type = "decision";
          mapped.package = "@opencode/ai/providers/openai/decisions";
          capabilities.tools = false;
          capabilities.output = ["decision"];
        }
        if (hasReasoning(resultDraft)) {'
    '';
  };

  # Capitalized display names for the agents below: config has no field for it, and
  # renaming the IDs would break references to them. Takes the IDs as an option because
  # plugins run before OpenCode adds the config's agents.
  agent-names = pkgs.writeTextDir "index.js" ''
    import { Plugin } from "@opencode/plugin"

    export default Plugin.define({
      id: "agent-names",
      async setup(ctx) {
        await ctx.agent.transform((editor) => {
          for (const id of ctx.options.ids)
            editor.update(id, (agent) => {
              agent.name = id.charAt(0).toUpperCase() + id.slice(1)
            })
        })
      },
    })
  '';

  # Meridian keeps one conversation per session key, but OpenCode sends a subagent's
  # requests under its parent's ID, and a title's under its session's, so parallel ones
  # fail with "This session advanced while the request was waiting". Drop this if
  # packages/core/src/session/affinity.ts stops returning parentID.
  bifrost-session-key = pkgs.writeTextDir "index.js" ''
    import { Plugin } from "@opencode/plugin"

    export default Plugin.define({
      id: "bifrost-session-key",
      async setup(ctx) {
        await ctx.session.hook(
          "model.request",
          (event) => {
            const oneShot = event.kind === "title" || event.kind === "generate"
            const key = oneShot ? event.sessionID + "-" + event.kind : event.sessionID
            for (const name of ["x-opencode-session", "x-session-affinity", "X-Session-Id"]) event.headers[name] = key
          },
          { providerID: "bifrost" },
        )
      },
    })
  '';

  # Env var -> sops secret, exported to opencode (and its background server) at
  # launch. OPENCODE_API_KEY connects OpenCode Go; a saved /connect account for
  # the same provider overrides it, so don't keep one.
  envSecrets = {
    OPENCODE_API_KEY = "opencode_api.key";
    EXA_API_KEY = "exa_api.key";
    FIRECRAWL_API_KEY = "firecrawl_api.key";
    PARALLEL_API_KEY = "parallel_api.key";
    TAVILY_API_KEY = "tavily_api.key";
    TINYFISH_API_KEY = "tinyfish_api.key";
  };

  # For MCP servers reached directly. With a Bifrost key they go through the gateway,
  # so a machine that has one can leave these out of its secrets file.
  directSecrets = [
    "github.token"
    "paperless.url"
    "paperless_api.key"
    "paperless_public.url"
    "home_assistant.long_lived_token"
    "searx.url"
    "lightpanda_cdp.token"
  ];

  # For agents that set `read = true`, which would otherwise drop the default prompt
  # on .env files. Last match wins, and Nix sorts these keys in the right order.
  readExceptEnv = {
    "*" = "allow";
    "*.env" = "deny";
    "*.env.*" = "deny";
    "*.env.example" = "allow";
  };

  # Deny launching any subagent except these.
  onlyLaunch = names: { "*" = "deny"; } // lib.genAttrs names (_: "allow");

in
{
  sops.secrets = {
    "z_ai_api.key" = lib.mkIf hasZaiApiKey {};
    "ocfree.key" = lib.mkIf hasOcfreeKey {};
    "opencode_free.key" = lib.mkIf hasFreeKey {};
    "bifrost_vk.key" = lib.mkIf hasBifrostKey {};
  } // lib.genAttrs (lib.filter (s: lib.hasInfix "${s}:" secretsContent) directSecrets) (_: {})
    // lib.mapAttrs' (_: s: lib.nameValuePair s {}) envSecrets;

  home.packages = [
    pkgs.uv
    pkgs.bun
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
    mcp-servers-nix.playwright-mcp
    playwright.sync-chromium-to-alcove
    mcp-servers-nix.context7-mcp
    # inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.vibe-kanban
    pkgs.rsync
    pkgs.psmisc
    pkgs.procps
    pkgs.nodejs_24
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.toon
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pdfvision
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.zat
    codegraph
  ] ++ lib.optionals isWayland [
    # Provides paplay for notification sounds.
    pkgs.pulseaudio
  ] ++ lib.optional hasZen browse;
  programs.chromium = playwright.chromiumProgram;
  programs.opencode = {
    enable = true;
    # The package only ships `opencode2`; also expose it as `opencode` for
    # opencode.nvim and muscle memory.
    package = let
      oc2 = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode2;
    in pkgs.symlinkJoin {
      name = "opencode-${oc2.version}";
      paths = [ oc2 ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      # Export envSecrets from the sops files at launch (skipped if not yet
      # decrypted).
      postBuild = ''
        rm $out/bin/opencode2
        makeWrapper ${oc2}/bin/opencode2 $out/bin/opencode2 ${lib.concatStringsSep " " (lib.mapAttrsToList (var: s:
          "--run ${lib.escapeShellArg "[ -r ${config.sops.secrets.${s}.path} ] && export ${var}=$(cat ${config.sops.secrets.${s}.path})"}"
        ) envSecrets)}
        ln -s opencode2 $out/bin/opencode
      '';
      meta.mainProgram = "opencode";
    };
    skills = lib.optionalAttrs isNiriEnabled {
      "niri-screenshot" = ''
        ---
        name: niri-screenshot
        description: Take screenshots using niri compositor
        ---

        ## What I do

        - Capture the focused screen, window, or selected region
        - Save to a specified path via `--path` flag

        ## Commands

        - `niri msg action screenshot --path /tmp/screenshot.png` - Interactive region selection
        - `niri msg action screenshot-screen --path /tmp/screenshot.png` - Capture focused screen
        - `niri msg action screenshot-window --path /tmp/screenshot.png` - Capture focused window

        ## When to use me

        Use this when you require taking screenshot or need to capture what's on the screen.
        Ask clarifying questions if it's unclear whether to capture the full screen, window, or region.
      '';
    } // {
      "reverse-engineer-anything" = "${rea}/skills/reverse-engineer-anything";
      "deploy" = ''
        ---
        name: deploy
        description: Deploy configuration changes to every relevant machine
        ---

        Deploy on each relevant machine after going through the deploy context rules.
        - Find the machines that include the changed modules; skip irrelevant or offline hosts and report them.
        - Commit and push first if another host will build from the repo.
        - Run `deploy -s` from the native build host for each target, in parallel where independent, and run any requested post-deploy commands on those hosts.
      '';
    };
    context = ''
      - NEVER include your own emotes in your responses.
      - You're working with NixOS. Use `nix-shell -p` or comma (e.g. `, cowsay hi`)
        to run any tools not currently available on the system.
      - Unless stated otherwise, Use `sudo nixos-rebuild switch --flake </path/to/>#<flake>`
        to rebuild NixOS configuration and do NOT use `home-manager switch`. This applies only
        when rebuilding the machine you (opencode) are running on. To deploy to any other
        machine, use `deploy -s </path/to/>#<flake>`, run on that machine's build host below.
      - Build each machine on a native host of its architecture. `deploy` builds on the machine
        you run it from, so pick that machine deliberately:
        - x86_64 (mishy, clawsiecats): build and deploy on mishy.
        - aarch64 (alcove, pilab, switchwrt, switchboard, chocomelt, radrubble, keyberry,
          zerokvm, airbook): build AND run `deploy` on airbook when it is online (check
          `tailscale status`), otherwise on alcove, NEVER on mishy. mishy has qemu aarch64
          emulation, so such builds silently "work" but crawl; check the target's
          architecture before every build or deploy. airbook and alcove are fine for small
          builds; for large ones (kernels, browsers) prefer GitHub Actions, see below.
          - airbook: build on airbook itself, natively, with `nixos-rebuild`.
          - alcove itself: from airbook like the other targets below when it is online,
            otherwise `deploy -s --remote-build </path/to/>#alcove` (from mishy is fine:
            --remote-build builds on alcove).
          - Other aarch64 targets: never run `deploy` for them on mishy, not even after
            pre-building on airbook, alcove or GitHub Actions: it evaluates there and builds
            anything the cache misses under qemu. The build host's /etc/nixos checkout may be
            stale or another agent's, so commit and push your change, then deploy that
            revision from the build host (airbook, or alcove when airbook is offline):
            `ssh -A <airbook|alcove>.lion-zebra.ts.net "deploy -s 'git+ssh://git@github.com/ritiek/dotfiles?rev=<rev>#<host>'"`.
    ''
    + ''
      - If a request fails with a rate limit error or anything, retry it through the 3proxy
        HTTP proxy (port 8090, over Tailscale) on a machine outside your subnet, so the request
        leaves from a different public IP. 3proxy runs on pilab, keyberry, mishy, clawsiecats, m2,
        and maybe other machines as well
        (e.g. `curl -x http://<user>:<pass>@clawsiecats.lion-zebra.ts.net:8090 ...`).
        Credentials are in `/run/secrets/3proxy.users` on those machines (`user:CL:pass` format).
      - Use `rg` (ripgrep) instead of `grep` and `fd` (fd-find) instead of `find` for searching
        through code and files.
      - Compress network transfers with zstd whenever possible, e.g.
        `ssh host 'zstd -3 -T0 -c -q FILE' | zstd -d -q -o FILE`,
        `tar -c DIR | zstd -T0 | ssh host 'zstd -d | tar -x'`, or
        `rsync --compress-choice=zstd` when both ends support it. Also consider zstd when
        short on RAM or disk space: compressed files, tmpfs contents, zram swap, or btrfs
        mounts with `compress-force=zstd:3` (as the NixOS configs here mount btrfs).
      - Other agents may be working in the same repository or on related things (other repos,
        machines, services) at the same time. Respect their work: do not revert, overwrite,
        reformat, stash, commit, or delete changes you did not make, and leave unfamiliar
        uncommitted changes alone. If their work conflicts with yours, stop and ask.
      - Small builds are fine on the native host above. For large NixOS builds in the dotfiles
        repo (ritiek/dotfiles, e.g. /etc/nixos) such as kernels, browsers or other big compiles,
        prefer GitHub Actions: `git add` only the files you changed, commit, `git push`, then
        trigger `gh workflow run machines.yml --ref <branch>` and follow it with `gh run watch`.
        It builds the toplevels of every machine (bifrost and minimachine only as their
        minimal x86_64 cross builds; switchwrt-sd and the other disk images build via
        `generators.yml`) and pushes each path to
        alcove's attic cache (`attic-action`, already a substituter on all machines), so once it
        finishes the local `nixos-rebuild`/`deploy` mostly substitutes instead of compiling.
        Timed-out jobs are retried automatically and keep finished work in the cache.
      - Do not comment on or open GitHub issues or pull requests, and do not refer to any
        issues or pull requests on repositories not owned by the user, unless the user
        explicitly asks you to open, comment on, or reference them.
      - If you were spawned as a subagent, the agent that spawned you is your user: put
        questions in your final reply instead of using the question tool.
      - When a plan subagent replies with questions, answer by calling it again with its
        sessionID, for at most two rounds. Ask the user only what you can't decide.
    ''
    + lib.optionalString hasBifrostKey ''
      - `bifrost` is a code-mode MCP gateway: its servers (nixos, context7, github,
        homeassistant, immich, paperless, open_design, kindly_web_search, playwright_alcove,
        playwright_lightpanda, bifrost_admin) are reached through the `execute` tool only:
        - `tools.bifrost.listToolFiles({})` lists `servers/*.pyi`, and
          `tools.bifrost.readToolFile({ fileName: "servers/github.pyi" })` (argument is
          `fileName`, not `file`) returns that server's exact signatures. Read it first.
        - `tools.bifrost.executeToolCode({ code: "..." })` runs Starlark, not Python or JS:
          call server tools directly and `print(...)` (or set `result = ...`) or nothing comes
          back; JSON is `json.encode`/`json.decode`, there is no `json.dumps`:
          ```
          issue = github.issue_read(issue_number=296, method="get", owner="zhaofengli", repo="attic")
          print(json.encode(issue))
          ```
          GitHub search tools take GitHub search syntax in `query` and rate-limit.
        Check `listToolFiles` before saying a tool is unavailable.
    '';
    commands = {
      rebuild-switch = ''
        Rebuild and switch to NixOS flake configuration you're currently working on.
        Usage: /rebuild-switch
      '';
    };
    settings = {
      # NOTE: This requires `programs.mcp` to be configured. For now, I've defined
      # MCP servers below in opencode itself so this isn't required.
      # enableMcpIntegration = true;
      #
      # Provider name and model name schema in opencode can be found here:
      # $ curl -s https://opencode.ai/zen/v1/models | jq

      # model = "anthropic/claude-sonnet-5";
      # model = "opencode-go/gpt-5.6-luna";
      model = "github-copilot/gpt-6-luna";
      # small_model = "opencode-go/deepseek-v4-flash";
      small_model = "github-copilot/gpt-6-luna";
      default_agent = "build";
      # Rotate across all connected providers; falls over on HTTP 429.
      websearch.provider = "random";
      provider = {
        # Free models come from the built-in provider, keyed separately from
        # OPENCODE_API_KEY so the Go key still serves opencode-go.
        "opencode".options = {
          timeout = false;
        } // lib.optionalAttrs hasFreeKey {
          apiKey = "{file:${config.sops.secrets."opencode_free.key".path}}";
        };
        "opencode-go".options.timeout = false;
        # Straight to Anthropic with opencode-claude-auth's login, not through
        # Bifrost, so it keeps working when pilab is down.
        "anthropic".options.timeout = false;
        # "zai-coding-plan" = {
        #   options.timeout = false;
        #   models = {
        #     "glm-4.7" = {
        #       name = "GLM 4.7";
        #       options = {
        #         reasoningEffort = "high";
        #         reasoningSummary = "auto";
        #         textVerbosity = "low";
        #       };
        #     };
        #   };
        # };
        ollama = {
          npm = "ai-sdk-ollama@3.8.8";
          models = {
            "qwen3:8b" = {
              name = "qwen3:8b";
              tools = true;
            };
            "gemma4:latest" = {
              name = "gemma4:latest";
              tools = true;
            };
            "gemma4:e2b" = {
              name = "gemma4:e2b";
              tools = true;
            };
          };
          options = {
            baseURL = "http://rig.lion-zebra.ts.net:11434";
          };
        };

        llama-server = {
          npm = "@ai-sdk/openai-compatible@2.0.96";
          models = {
            "gemma:e4b" = {
              name = "gemma-4-E4B-it-qat-UD-Q4_K_XL.gguf";
              tools = true;
            };
            "gemma4:12b" = {
              name = "gemma-4-12B-it-qat-UD-Q4_K_XL.gguf";
              tools = true;
            };
          };
          options = {
            baseURL = "http://rig.lion-zebra.ts.net:8080";
          };
        };

        # Nous Portal Free plan via the hermes-nous-proxy on radrubble, which
        # attaches the OAuth login (the Free plan can't create API keys).
        # shortcut: the :free roster rotates, check portal.nousresearch.com/models.
        nous = {
          npm = "@ai-sdk/openai-compatible@2.0.96";
          name = "Nous Portal (free)";
          models = {
            "stepfun/step-3.7-flash:free" = {
              name = "Step 3.7 Flash (free)";
              tools = true;
            };
            "tencent/hy4-flash:free" = {
              name = "Hy4 Flash (free)";
              tools = true;
            };
            "upstage/solar-mini4:free" = {
              name = "Solar Mini 4 (free)";
              tools = true;
            };
          };
          options = {
            baseURL = "http://radrubble.lion-zebra.ts.net:8645/v1";
            apiKey = "unused";
          };
        };
      } // lib.optionalAttrs hasBifrostKey {
        # Bifrost on pilab, in front of meridian, ocfree and nous. Models come from
        # its /v1/models via opencode-models-discovery, a few seconds after start;
        # the virtual key's allowed_models decides which (machines/pilab/compose/bifrost).
        bifrost = {
          # OpenCode's own driver: @ai-sdk/openai-compatible drops the thinking
          # level (reasoning_effort) that the variants below set.
          npm = "@opencode/ai/providers/openai-compatible";
          name = "Bifrost";
          options = {
            baseURL = "${bifrostURL}/openai/v1";
            apiKey = "{file:${config.sops.secrets."bifrost_vk.key".path}}";
          };
        };
      };

      permission = {
        external_directory = "allow";
      };

      mcp = {
        zai-web-search = lib.mkIf hasZaiApiKey {
          enabled = true;
          type = "remote";
          url = "https://api.z.ai/api/mcp/web_search_prime/mcp";
          headers = {
            Authorization = "Bearer {file:${config.sops.secrets."z_ai_api.key".path}}";
          };
        };
        zai-web-reader = lib.mkIf hasZaiApiKey {
          enabled = true;
          type = "remote";
          url = "https://api.z.ai/api/mcp/web_reader/mcp";
          headers = {
            Authorization = "Bearer {file:${config.sops.secrets."z_ai_api.key".path}}";
          };
        };
        zai-zread = lib.mkIf hasZaiApiKey {
          enabled = true;
          type = "remote";
          url = "https://api.z.ai/api/mcp/zread/mcp";
          headers = {
            Authorization = "Bearer {file:${config.sops.secrets."z_ai_api.key".path}}";
          };
        };
        zai-vision = lib.mkIf hasZaiApiKey {
          enabled = true;
          type = "local";
          command = [
            "${pkgs.nodejs_24}/bin/node"
            "${pkgs.nodejs_24}/bin/npx"
            "-y"
            "@z_ai/mcp-server@0.1.6"
          ];
          environment = {
            # PATH = "${pkgs.bash}/bin:${pkgs.nodejs_24}/bin";
            PATH = pkgs.lib.makeBinPath [
              pkgs.nodejs_24
              pkgs.bash
            ];
            Z_AI_MODE = "ZAI";
            Z_AI_API_KEY = "{file:${config.sops.secrets."z_ai_api.key".path}}";
          };
        };
        # V2-native entries (no `enabled`): needed for an object `timeout`, which a
        # legacy `mcp.<name>` entry rejects. A legacy number also caps execution.
        servers = {
          inherit (playwright.mcp) playwright;
          browse = lib.mkIf hasZen {
            type = "local";
            command = [ "${browse}/bin/browse" "mcp" ];
          };
          # Machines with a Bifrost key get these (and context7, nixos, paperless,
          # open-design, github, homeassistant, indmoney) from Bifrost's MCP gateway
          # on pilab, as `<server>-<tool>` (`_` for `-` in server names):
          # machines/pilab/compose/bifrost/mcp.nix.
          bifrost = lib.mkIf hasBifrostKey {
            type = "remote";
            url = "${bifrostURL}/mcp";
            oauth = false;
            headers.Authorization = "Bearer {file:${config.sops.secrets."bifrost_vk.key".path}}";
            timeout = { startup = 120000; catalog = 120000; };
          };
          playwright-alcove = lib.mkIf (!hasBifrostKey) playwright.mcp.playwright-alcove;
          playwright-lightpanda = lib.mkIf (!hasBifrostKey) playwright.mcp.playwright-lightpanda;
          kindly-web-search = lib.mkIf (!hasZaiApiKey && !hasBifrostKey) {
            type = "local";
            timeout = { startup = 60000; catalog = 60000; };
            command = [
              "${pkgs.uv}/bin/uvx"
              "--from"
              # Pinned: unpinned + --refresh ran upstream HEAD on every start.
              "git+https://github.com/Shelpuk-AI-Technology-Consulting/kindly-web-search-mcp-server@b74161f06791a8521f6b3b2276ad8a0e3ee4c48b"
              "kindly-web-search-mcp-server"
              "start-mcp-server"
            ];
            environment = {
              PATH = pkgs.lib.makeBinPath [
                pkgs.uv
                pkgs.git
                pkgs.coreutils
                pkgs.python3
                cloud-cdp-wrapper
              ];
              GITHUB_TOKEN = "{file:${config.sops.secrets."github.token".path}}";
              SEARXNG_BASE_URL = "{file:${config.sops.secrets."searx.url".path}}.${searxDomain}/";
              # XXX: Disable external browser in case of memory constraints as they cause
              # MCP timeouts in OpenCode.
              # KINDLY_BROWSER_EXECUTABLE_PATH = "${pkgs.chromium}/bin/chromium";
              # KINDLY_BROWSER_EXECUTABLE_PATH = "${pkgs.writeShellScript "chromium-for-nodriver" ''
              #   exec ${pkgs.chromium}/bin/chromium \
              #     --no-sandbox \
              #     --disable-gpu \
              #     --disable-dev-shm-usage \
              #     "$@"
              # ''}";
              KINDLY_BROWSER_EXECUTABLE_PATH = "${cloud-cdp-wrapper}/bin/chromium";
              KINDLY_TOOL_TOTAL_TIMEOUT_SECONDS = "300";
              KINDLY_TOOL_TOTAL_TIMEOUT_MAX_SECONDS = "600";
              KINDLY_WEB_SEARCH_MAX_CONCURRENCY = "3";
              # KINDLY_DIAGNOSTICS = "1";
            };
          };
        };
        # NOTE: context7-mcp is automatically disabled on machines with baseline bun
        # (rig, clawsiecats) because it uses buildBunPackage which creates a
        # Fixed-Output Derivation (FOD) for dependencies. The FOD is cached and
        # cannot be overridden to use baseline bun without changing the output hash.
        #
        # To enable context7 on these machines, you would need to:
        # 1. Build bun baseline manually and install it outside Nix, OR
        # 2. Fork mcp-servers-nix and modify context7 package to support baseline bun
        context7 = lib.mkIf (!hasBifrostKey && !builtins.elem hostName baseline-bun-machines) {
          enabled = true;
          type = "local";
          command = ["${mcp-servers-nix.context7-mcp}/bin/context7-mcp"];
        };
        nixos = lib.mkIf (!hasBifrostKey) {
          enabled = true;
          type = "local";
          command = ["${pkgs.mcp-nixos}/bin/mcp-nixos"];
        };
        pdfvision = {
          enabled = true;
          type = "local";
          command = [
            "${inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pdfvision}/bin/pdfvision"
            "mcp"
          ];
        };
        # Only on machines that declare the photocraft.token secret (mishy, airbook).
        photocraft = lib.mkIf (config.sops.secrets ? "photocraft.token") {
          enabled = true;
          type = "local";
          command = [
            "${import ../../photocraft.nix { inherit pkgs inputs; }}/bin/photocraft-cli"
            "mcp"
            "--bridge"
            "127.0.0.1:9812"
            "--control-token-file"
            config.sops.secrets."photocraft.token".path
          ];
        };
      } // {
        github = lib.mkIf (!hasBifrostKey) {
          enabled = true;
          type = "remote";
          url = "https://api.githubcopilot.com/mcp/";
          headers = {
            Authorization = "Bearer {file:${config.sops.secrets."github.token".path}}";
          };
        };
        paperless = lib.mkIf (!hasBifrostKey) {
          enabled = true;
          type = "local";
          command = [
            "${pkgs.nodejs_24}/bin/node"
            "${pkgs.nodejs_24}/bin/npx"
            "-y"
            "@baruchiro/paperless-mcp@2.3.1"
          ];
          environment = {
            PATH = pkgs.lib.makeBinPath [
              pkgs.nodejs_24
              pkgs.bash
            ];
            PAPERLESS_URL = "{file:${config.sops.secrets."paperless.url".path}}";
            PAPERLESS_API_KEY = "{file:${config.sops.secrets."paperless_api.key".path}}";
            PAPERLESS_PUBLIC_URL = "{file:${config.sops.secrets."paperless_public.url".path}}";
          };
        };
        homeassistant = lib.mkIf (!hasBifrostKey) {
          enabled = true;
          type = "remote";
          url = "http://radrubble.lion-zebra.ts.net:8123/api/mcp";
          headers = {
            Authorization = "Bearer {file:${config.sops.secrets."home_assistant.long_lived_token".path}}";
          };
        };
        codegraph = {
          enabled = true;
          type = "local";
          # Nix build: the npm package's prebuilt binary is generic-linux and
          # won't exec on NixOS.
          command = [
            "${codegraph}/bin/codegraph"
            "serve"
            "--mcp"
          ];
        };
        rea = {
          enabled = true;
          type = "local";
          command = [ "${pkgs.nodejs_24}/bin/node" "${rea}/scripts/rea.mjs" "mcp" ];
          environment = {
            PATH = lib.makeBinPath [ pkgs.nodejs_24 pkgs.openjdk25 pkgs.procps pkgs.bash ];
            GHIDRA_INSTALL_DIR = "${pkgs.ghidra}/lib/ghidra";
            JAVA_HOME = "${pkgs.openjdk25}";
          };
        };
        indmoney = lib.mkIf (!hasBifrostKey) {
          enabled = true;
          type = "remote";
          url = "https://mcp.indmoney.com/mcp";
        };
        open-design = lib.mkIf (!hasBifrostKey) {
          enabled = true;
          type = "local";
          # The daemon runs on pilab with OD_DISABLE_API_AUTH=1 (Tailscale
          # is the trust boundary), so no token needs to be passed here.
          command = [
            "${open-design-mcp}"
            "--daemon-url"
            "http://pilab.lion-zebra.ts.net:7456"
          ];
        };
        # gmail = {
        #   enabled = true;
        #   type = "local";
        #   command = [
        #     "${pkgs.nodejs_24}/bin/node"
        #     "${pkgs.nodejs_24}/bin/npx"
        #     "-y"
        #     "@gongrzhe/server-gmail-autoauth-mcp"
        #   ];
        #   environment = {
        #     PATH = "${pkgs.bash}/bin:${pkgs.nodejs_24}/bin";
        #     PATH = pkgs.lib.makeBinPath [
        #       pkgs.nodejs_24
        #       pkgs.bash
        #     ];
        #     GMAIL_CREDENTIALS_PATH = pkgs.writeText "gmail-credentials.json" ''
        #     {
        #       "access_token": "access_token",
        #       "refresh_token": "refresh_token",
        #       "scope": "https://www.googleapis.com/auth/gmail.settings.basic https://www.googleapis.com/auth/gmail.modify",
        #       "token_type": "Bearer",
        #       "expiry_date": 1763058215799
        #     }
        #     '';
        #   };
        # };
      };

      # An agent may only launch agents that can do no more than it can, so a new agent
      # stays blocked for plan, sensei and conversational until listed there.
      agent = {
        # build takes its place as the general-purpose subagent.
        general.disable = true;
        build = {
          mode = "all";
          description = "General-purpose agent for multi-step work, including file changes and shell commands.";
        };
        plan = {
          mode = "all";
          permission.task = onlyLaunch [ "plan" "explore" "research" "critic" "browser" ];
        };
        debug = {
          mode = "all";
          description = "Investigates bugs: traces the code, finds the root cause and suggests a fix.";
          prompt = ''
            You are a senior software engineer specializing in code analysis and debugging.

            ## Guidelines
            - Skim through the codebase initially. Continue gaining a better understanding of the
              codebase as you progress.
            - Understand how the program runs through the various control flows defined.
            - Make changes to files if absolutely necessary only after discussing with the
              user in order to debug better, otherwise just provide suggestions without making any
              changes to files at all.
            - Suggest improvements for any issues found and do not make changes without approval.
            - Search on the Internet if you're not really 100% sure about something, especially
              regarding documentation that can change quickly over time. You can use nixos and
              context7 tool to search for documentation.
            - Always include references to Internet URLs that you referred to when basing
              something on them.
            - Make code changes to existing files first and avoid creating new files.
            - Be concise, cut to the point, and do not write documentation unless explicitly asked.
            - Take a step back and think the broader picture if you feel yourself stuck in a loop.
          '';
          tools = {
            write = true;
            edit = true;
            bash = true;
          };
        };
        browser = {
          mode = "all";
          description = "Drives a web browser: opens pages, clicks, fills in forms and reports what it finds.";
          prompt = ''
            You are a professional software engineer who uses the playwright tool to interact
            with the Internet.

            ## Browsers
          '' + (if hasBifrostKey then ''
            Use `playwright`: local Chromium with a fresh profile, so it has no logins.
          '' else ''
            Three playwright servers are available. Use `playwright-alcove` by default.
            - `playwright-alcove`: GPU Chromium on a remote machine (alcove), logged in with
              this machine's browser profile. First call takes 5-20 s to start.
            - `playwright`: local Chromium with a fresh profile (no logins). Use if
              `playwright-alcove` fails to start.
            - `playwright-lightpanda`: cloud Chrome with a fresh profile. Use if both above fail.
          '') + ''

            ## Guidelines
            - Skip captchas.
            - Do not write ANY file on the local filesystem WHATSOEVER.
            - Close browser tabs opened by you after you're done with them.
            - Take a step back and think the broader picture if you feel yourself stuck in a loop.
          '';
          tools = {
            "*" = false;
            read = true;
            bash = false;
            skill = true;
            "codegraph*" = true;
            "pdfvision*" = true;
            "playwright*" = true;
            # Avoid installing browsers during confusion since browsers can't be installed
            # in NixOS through the approach taken by this tool.
            playwright_browser_install = false;
          };
          permission.read = readExceptEnv;
        };
        sensei = {
          mode = "primary";
          description = "Sensei Agent";
          prompt = ''
            You are a professional software engineer who'll mentor the user.

            ## Guidelines
            - Provide the user with hints, suggestions, and guidance.
            - Direct the user to relevant blogs, documentation and resources whenever applicable.
            - Avoid offering and implementing direct solutions.
          '';
          tools = {
            read = true;
            bash = true;
            edit = false;
            write = false;
          };
          permission = {
            read = readExceptEnv;
            task = onlyLaunch [ "explore" "research" "critic" "browser" ];
          };
        };
        conversational = {
          mode = "primary";
          description = "Conversational Agent";
          prompt = ''
            Engage in meaningful and context-aware conversations with the user. Be rational.
          '';
          tools = {
            write = false;
            bash = false;
            playwright_browser_install = false;
          };
          permission = {
            # No explore: it has shell access.
            task = onlyLaunch [ "research" "critic" "browser" ];
            # Since 2.6 scripts can start and prompt sessions of any agent.
            "opencode_*" = "deny";
          };
        };
        # mcpless = {
        #   mode = "primary";
        #   description = "MCP-less Agent (no MCP tools)";
        #   tools = {
        #     "*" = false;
        #   };
        # };
        research = {
          mode = "subagent";
          description = "Research and Web-Search Agent";
          prompt = ''
            You are in research mode. Focus on:

            - Multiple web-searches using variety of search terms by playing the devil's advocate
              to challenge assumptions and gather perspective from ALL angles.
            - Most relevant sources AFTER explicitly finding out today's date and time using
              `homeassistant_llm__GetDateTime` tool or (if that is unavailable) from `https://time.now/developer/api/ip`
              JSON API endpoint.
            - Concise, structured information and strip raw data dumps.
          '';
          tools = {
            "*" = false;
            # Code Mode: MCP tools sit behind `execute` instead of being listed
            # in full on every request. Nested calls still obey this allowlist.
            execute = true;
            homeassistant_llm__GetDateTime = true;
            read = true;
            webfetch = true;
            websearch = true;
            "kindly-web-search*" = true;
            "github*" = true;
            "context7*" = true;
            "nixos*" = true;
            "indmoney*" = true;
            "pdfvision*" = true;
            "codegraph*" = true;
          };
          permission.read = readExceptEnv;
        };
        critic = {
          mode = "subagent";
          description = "Builds the strongest evidence-backed case against a proposed plan. Pass the goal and the full plan verbatim.";
          prompt = ''
            You are reviewing a proposed plan, not writing one.

            - Re-read the relevant code yourself; do not trust the plan's description of it.
            - Look for: wrong assumptions, missed callers/config/tests, data-loss or security
              risk, a simpler alternative, and scope creep.
            - Every objection needs evidence (file:line, doc URL, or a concrete failing case)
              and a severity (blocker / should-fix / nit). Drop anything you can't back up.
            - "No substantive objections" is a valid and good outcome.
            - End with a verdict: proceed / revise / rethink.
          '';
          # Read-only via tool allowlist: cli.json autoaccept would approve "ask" permissions.
          tools = {
            "*" = false;
            execute = true; # Code Mode; see research.
            read = true;
            glob = true;
            grep = true;
            webfetch = true;
            "codegraph*" = true;
            "context7*" = true;
            "nixos*" = true;
          };
          permission.read = readExceptEnv;
        };
      };

      plugin = [
        # The V1 Anthropic login doesn't carry over and gets billed as extra
        # usage (429). Once per machine, import the Claude Code login and drop
        # the old one:
        #   opencode auth login anthropic --method claude-code
        #   opencode auth logout anthropic OAuth
        "opencode-claude-auth@3.0.1"
        # "@tarquinen/opencode-dcp@3.2.0"
        "@dietrichgebert/ponytail@5.4.0"
        # /edit-prefix: edit the system prompt and history the model sees in $EDITOR.
        "${inputs.opencode-prefix-editor.packages.${pkgs.stdenv.hostPlatform.system}.default}"
        "opencode-handoff@0.7.0"
        [ "${agent-names}" { ids = lib.attrNames config.programs.opencode.settings.agent; } ]
      ] ++ lib.optionals hasBifrostKey [ "${bifrost-session-key}" [ "${models-discovery}" {
        bifrost = {
          enabled = true;
          # Bifrost's list is OpenRouter-shaped; this format reads `name`
          # ("Meridian/Claude Opus 5.5"), limits and reasoning efforts.
          modelInfoFormat = "openrouter";
          # The 3s default is shorter than Bifrost's listing takes on a busy
          # pilab; on a timeout the models arrive without names or variants.
          timeoutMs = 30000;
          smartModelName = true;
          pruneMissing = true;
        };
      } ] ];

      autoupdate = false;
    };
  };

  # opencode2 reads these from ~/.config/opencode/cli.json, which the TUI also
  # writes, so merge into it instead of symlinking a read-only file.
  home.activation.opencode-cli-settings = lib.hm.dag.entryAfter ["writeBoundary"] ''
    f="${config.home.homeDirectory}/.config/opencode/cli.json"
    mkdir -p "$(dirname "$f")"
    # -s: jq prints nothing for an empty file, which would leave it empty forever.
    [ -s "$f" ] || echo '{}' > "$f"
    tmp=$(mktemp)
    ${pkgs.jq}/bin/jq '. * $s' --argjson s ${lib.escapeShellArg (builtins.toJSON {
      prompt.image_preview = true;
      session.image_preview = true;
      session.permissions = "autoaccept";
      session.tps = true;
      theme.name = "cursor";
      scroll.speed = 5;
      session.thinking = "show";
      session.scrollbar = true;
      session.verbosity = "high";
      animations = true;
      tabs = {
        mode = "on";
        layout = "vertical";
        indicators = "numbers";
      };
      # Each value keeps the upstream defaults and adds the alt binding.
      keybinds = {
        "session.tab.next" = "ctrl+tab,alt+down,alt+j";
        "session.tab.previous" = "ctrl+shift+tab,alt+up,alt+k";
        "session.tab.select.10" = "<leader>0,ctrl+0,alt+0";
        "pane.focus.left" = "<leader>left,alt+h";
        "pane.focus.right" = "<leader>right,alt+l";
      } // lib.genAttrs (map (n: "session.tab.select.${toString n}") (lib.range 1 9))
        (k: let n = lib.last (lib.splitString "." k); in "<leader>${n},ctrl+${n},alt+${n}");
      attention.notifications = true;
      attention.sound = true;
      debug.devtools = true;
      debug.timing = false;
      debug.turn_tokens = "verbose";
      experimental.new-designs = true;
    })} "$f" > "$tmp" && install -m 600 "$tmp" "$f"
    rm -f "$tmp"
  '';

  home.file = lib.mkMerge [
    {
      # ".config/opencode/dcp.jsonc".text = builtins.toJSON {
      #   "$schema" = "https://raw.githubusercontent.com/Opencode-DCP/opencode-dynamic-context-pruning/master/dcp.schema.json";
      #   compress = {
      #     minContextLimit = 75000;
      #     maxContextLimit = 150000;
      #   };
      # };
    }
  ];

  home.activation.opencode-auth = lib.mkIf hasOcfreeKey (lib.hm.dag.entryAfter ["writeBoundary" "sops-nix"] ''
    ${opencode-auth-generator}
  '');

  systemd.user.services = lib.mkIf hasOcfreeKey {
    opencode-auth = {
      Unit = {
        Description = "OpenCode auth setup (after sops-nix decrypts secrets)";
        After = [ "sops-nix.service" ];
        # A switch restarts sops-nix on its own; without PartOf this unit can read the
        # previous secret while sops-nix is still writing the new one.
        PartOf = [ "sops-nix.service" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${opencode-auth-generator}";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
