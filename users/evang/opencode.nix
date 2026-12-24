{
  config,
  lib,
  pkgs,
  ...
}:
let
  workspace = "/home/evang/Opencode-Documents";
  onlyModel = "deepseek-v4.1-flash";
  model = "opencode-go/${onlyModel}";

  # opencode-go catalog from models.dev on 2026-12-23. OpenCode V2 ignored
  # providers.<id>.whitelist, so every other catalog model is disabled one by
  # one. Recheck this list (and `opencode models`) when OpenCode adds models.
  opencodeGoModels = [
    "beam-contributor"
    "beam-free"
    "cat-jam-free"
    "claude-haiku-5-5"
    "crouton-alpha-free"
    "deepseek-v4-pro"
    "deepseek-v4.1-flash-fast"
    "gemini-4-argon"
    "gemini-4-argon-contributor"
    "glm-5.2"
    "glm-5.3"
    "glm-5.3-fast"
    "glm-5.3-flash"
    "glm-5.4"
    "gpt-5.6-luna"
    "gpt-6-luna"
    "grok-4.7"
    "hungerg-free"
    "hy3"
    "hy4"
    "hy4-flash"
    "hy4-preview"
    "iceman-contributor-free"
    "kimi-k3"
    "kimi-k3.1-pro"
    "kimi-k3.1-pro-fast"
    "kimi-k3.2-flash"
    "longcat-2.0"
    "longcat-2.5"
    "longcat-2.5-free"
    "longcat-2.5-preview-free"
    "mimo-v2.5"
    "mimo-v2.5-pro"
    "mimo-v2.6-flash"
    "mimo-v2.6-pro"
    "minimax-m2.7"
    "minimax-m3"
    "minimax-m3.1-flash"
    "minimax-m3.1-flash-free"
    "minimax-m4"
    "muse-ember-1.1"
    "muse-ember-1.1-free"
    "muse-spark-1.2-contributor"
    "muse-spark-1.3-contributor"
    "qwen3.7-plus"
    "qwen3.8-flash"
    "qwen3.8-max"
    "qwen4-max"
    "space-bunny"
    "step-5"
    "step-5-preview"
    "step-5-preview-free"
    "subq-savant-1.4-free"
  ];

  rule = effect: action: resource: { inherit effect action resource; };
  allow = rule "allow";
  deny = rule "deny";

  officeHelper = pkgs.writeShellScriptBin "opencode-office" ''
    exec ${pkgs.python3}/bin/python3 ${./office-helper.py} \
      ${lib.escapeShellArg workspace} \
      ${lib.escapeShellArg "${pkgs.libreoffice-qt}/bin/soffice"} "$@"
  '';

  # Small Qt dialog so "Nein" is guaranteed to be the default button.
  lookConfirm = pkgs.stdenv.mkDerivation {
    pname = "opencode-look-confirm";
    version = "1.0";
    dontUnpack = true;
    nativeBuildInputs = [
      pkgs.pkg-config
      pkgs.kdePackages.wrapQtAppsHook
    ];
    buildInputs = [ pkgs.kdePackages.qtbase ];
    buildPhase = ''
      runHook preBuild
      $CXX -std=c++17 -O2 -Wall -Wextra ${./look-confirm.cpp} \
        -o opencode-look-confirm $(pkg-config --cflags --libs Qt6Widgets)
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 opencode-look-confirm $out/bin/opencode-look-confirm
      runHook postInstall
    '';
  };

  # Look-only, consent-gated full-screen screenshot. The wrapper accepts no
  # arguments, asks through a native dialog with Nein as default, and stores
  # only one 0600 PNG inside the workspace .tools/look directory.
  lookHelper = pkgs.writeShellApplication {
    name = "opencode-look";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      if [ "$#" -ne 0 ]; then
        echo "opencode-look: no arguments accepted" >&2
        exit 2
      fi

      workspace_real="$(readlink -f -- "${workspace}" || true)"
      if [ "$workspace_real" != "${workspace}" ] || [ ! -d "$workspace_real" ]; then
        echo "opencode-look: workspace is unavailable" >&2
        exit 1
      fi

      tools="$workspace_real/.tools"
      look_dir="$tools/look"
      shot="$look_dir/screen.png"

      if [ -L "$tools" ] || [ -L "$look_dir" ]; then
        echo "opencode-look: refusing symlinked .tools/look" >&2
        exit 1
      fi
      if [ -e "$tools" ] && [ ! -d "$tools" ]; then
        echo "opencode-look: .tools is not a directory" >&2
        exit 1
      fi
      if [ -e "$look_dir" ] && [ ! -d "$look_dir" ]; then
        echo "opencode-look: .tools/look is not a directory" >&2
        exit 1
      fi

      umask 077
      mkdir -p -- "$look_dir"
      chmod 700 -- "$tools" "$look_dir"
      rm -f -- "$shot"

      if ! timeout 120s ${lookConfirm}/bin/opencode-look-confirm; then
        echo "opencode-look: permission denied or timed out; no screenshot was taken" >&2
        exit 1
      fi

      if ! timeout 30s ${pkgs.kdePackages.spectacle}/bin/spectacle \
        --background --nonotify --fullscreen --output "$shot" >/dev/null 2>&1; then
        rm -f -- "$shot"
        echo "opencode-look: screenshot failed" >&2
        exit 1
      fi

      for _ in $(seq 1 50); do
        if [ -s "$shot" ]; then
          break
        fi
        sleep 0.2
      done

      if [ -L "$shot" ] || [ ! -f "$shot" ] || [ ! -s "$shot" ]; then
        rm -f -- "$shot"
        echo "opencode-look: screenshot was not created" >&2
        exit 1
      fi

      signature="$(od -An -tx1 -N8 -- "$shot" | tr -d ' \n')"
      if [ "$signature" != "89504e470d0a1a0a" ]; then
        rm -f -- "$shot"
        echo "opencode-look: screenshot is not a PNG file" >&2
        exit 1
      fi

      chmod 600 -- "$shot"
      echo "Screenshot saved: .tools/look/screen.png"
    '';
  };
in
{
  home.packages = [
    officeHelper
    lookHelper
    pkgs.opencode-desktop
  ];

  programs.opencode = {
    enable = true;
    validateFiles.config = true;

    # Generic workspace guard in ~/.config/opencode/AGENTS.md. The personal
    # rules live only in the workspace AGENTS.md on t480.
    context = ''
      # Workspace check

      Your only allowed working directory is `/home/evang/Opencode-Documents`.

      Before using any tool or starting work, check the active working
      directory / project directory.

      - If it is exactly `/home/evang/Opencode-Documents`, continue normally
        and follow the workspace `AGENTS.md`.
      - If it is anything else, stop immediately. Do not use any tools, do not
        read or edit files, and do not try to continue the task. Tell her in
        German:

        "Das ist gerade nicht richtig eingerichtet. Ruf bitte deinen Bruder,
        er schaut sich das an."

      - If you cannot determine the working directory with certainty, treat
        it as not correct and use the same refusal.
    '';

    settings = {
      inherit model;
      default_agent = "helper";
      share = "disabled";
      update = "disable";
      # No formatters or LSP servers that could spawn unknown helper binaries.
      formatter = false;
      lsp = false;
      snapshots = false;

      agents = {
        helper = {
          description = "Patient helper for school and everyday computer questions";
          mode = "primary";
          inherit model;
        };
        build.disabled = true;
        plan.disabled = true;
        general.disabled = true;
        explore.disabled = true;
        title.model = model;
        summary.model = model;
        compaction.model = model;
      };

      policies = [
        (rule "deny" "provider.use" "*")
        (rule "allow" "provider.use" "opencode-go")
        (rule "deny" "mcp.use" "*")
        (rule "deny" "plugin.use" "*")
        (rule "deny" "skill.use" "*")
      ];

      providers."opencode-go".models =
        lib.genAttrs (lib.subtractLists [ onlyModel ] opencodeGoModels) (_: {
          disabled = true;
        })
        // {
          ${onlyModel} = {
            disabled = false;
          };
        };

      # V2 permissions are ordered and the LAST matching rule wins.
      permissions = [
        (deny "*" "*")
        (allow "read" "*")
        (allow "edit" "*")
        (allow "glob" "*")
        (allow "grep" "*")
        (allow "question" "*")
        (allow "websearch" "*")
        (allow "webfetch" "https://*")
        (allow "webfetch" "http://*")
        (allow "shell" "opencode-office")
        (allow "shell" "opencode-office *")
        (allow "shell" "opencode-look")
      ]
      ++ [
        # Hard denies last, so no earlier allow can override them.
        (deny "external_directory" "*")
        (deny "edit" "AGENTS.md")
        (deny "edit" "**/AGENTS.md")
        (deny "edit" ".opencode/**")
        (deny "edit" "**/.opencode/**")
        (deny "edit" ".tools/**")
        (deny "edit" "**/.tools/**")
        # Defence in depth in case OpenCode is ever started from home instead
        # of the workspace; external_directory already blocks these paths.
        (deny "read" ".config/**")
        (deny "read" "**/.config/**")
        (deny "read" ".local/**")
        (deny "read" "**/.local/**")
        (deny "read" ".ssh/**")
        (deny "read" "**/.ssh/**")
        (deny "read" "Documents/**")
        (deny "read" "**/Documents/**")
        (deny "read" "Downloads/**")
        (deny "read" "**/Downloads/**")
        (deny "read" "Desktop/**")
        (deny "read" "**/Desktop/**")
        (deny "edit" ".config/**")
        (deny "edit" "**/.config/**")
        (deny "edit" ".local/**")
        (deny "edit" "**/.local/**")
        (deny "edit" ".ssh/**")
        (deny "edit" "**/.ssh/**")
        (deny "edit" "Documents/**")
        (deny "edit" "**/Documents/**")
        (deny "edit" "Downloads/**")
        (deny "edit" "**/Downloads/**")
        (deny "edit" "Desktop/**")
        (deny "edit" "**/Desktop/**")
        # Keep research on the public internet, not on this machine or LAN.
        (deny "webfetch" "file://*")
        (deny "webfetch" "*://localhost*")
        (deny "webfetch" "*://127.*")
        (deny "webfetch" "*://10.*")
        (deny "webfetch" "*://192.168.*")
        (deny "webfetch" "*://172.16.*")
        (deny "webfetch" "*://172.17.*")
        (deny "webfetch" "*://172.18.*")
        (deny "webfetch" "*://172.19.*")
        (deny "webfetch" "*://172.2?.*")
        (deny "webfetch" "*://172.30.*")
        (deny "webfetch" "*://172.31.*")
        (deny "webfetch" "*://169.254.*")
        (deny "webfetch" "*://[::1]*")
      ];
    };
  };

  # Empty workspace folders only; AGENTS.md, anleitung.md, fuer_den_bruder.md
  # and her documents stay live on t480 and are deliberately not in git.
  home.activation.createEvangWorkspace = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    for dir in eingang fertig recherche archiv aussortiert .tools; do
      [[ -L "${workspace}/$dir" ]] || run mkdir -p "${workspace}/$dir"
    done
    if [ -d "${workspace}/.tools" ]; then
      run chmod 700 "${workspace}/.tools"
    fi
  '';
}
