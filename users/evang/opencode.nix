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

  # Start the CLI in the workspace even when it is launched from a terminal.
  # The desktop entry uses this same wrapper, so the active Location is the
  # workspace and external_directory rules cover the rest of her home.
  opencodeWrapped =
    pkgs.runCommand "opencode-${lib.getVersion pkgs.opencode}"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
        passthru = pkgs.opencode.passthru;
        meta = pkgs.opencode.meta;
      }
      ''
        mkdir -p $out/bin
        makeWrapper ${pkgs.opencode}/bin/opencode $out/bin/opencode \
          --run 'cd ${workspace} || exit 1'
      '';

  officeHelper = pkgs.writeShellScriptBin "opencode-office" ''
    exec ${pkgs.python3}/bin/python3 ${./office-helper.py} \
      ${lib.escapeShellArg workspace} \
      ${lib.escapeShellArg "${pkgs.libreoffice-qt}/bin/soffice"} "$@"
  '';

  # Only the icon is needed; keeping it in its own tiny derivation avoids
  # pulling the Electron desktop app into evang's closure.
  opencodeIcon = pkgs.runCommand "opencode-desktop-icon" { } ''
    mkdir -p $out/share/icons/hicolor/128x128/apps
    cp ${pkgs.opencode-desktop}/share/icons/hicolor/128x128/apps/opencode-desktop.png \
      $out/share/icons/hicolor/128x128/apps/opencode-desktop.png
  '';
in
{
  home.packages = [ officeHelper ];

  programs.opencode = {
    enable = true;
    package = opencodeWrapped;
    validateFiles.config = true;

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

  # The normal OpenCode launcher opens the terminal TUI in the workspace. The
  # Electron desktop app is project-based and ignores the working directory;
  # this wrapper guarantees the workspace is the active Location.
  xdg.desktopEntries."ai.opencode.desktop" = {
    name = "OpenCode";
    genericName = "AI helper";
    comment = "OpenCode helper for school and everyday questions";
    exec = "${pkgs.ghostty}/bin/ghostty -e ${opencodeWrapped}/bin/opencode";
    icon = "${opencodeIcon}/share/icons/hicolor/128x128/apps/opencode-desktop.png";
    categories = [
      "Development"
      "Education"
    ];
    terminal = false;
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
