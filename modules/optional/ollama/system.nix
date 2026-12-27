{
  config,
  inputs,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.my.ollama;

  # Unstable's open-webui closure currently fails its own build (stale
  # OpenTelemetry and pytest 9 expectations against the newer SQLAlchemy and
  # FastAPI packages). Reuse the stable package set instead; open-webui itself
  # is the same 0.14.1 version there. Drop this once unstable builds cleanly.
  stable = import inputs.nixpkgs-stable {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfree = true;
  };
  inherit (stable) open-webui;
in
{

  config = lib.mkIf cfg.enable {
    services.ollama = {
      enable = true;
      package = pkgs.ollama-cuda;
      environmentVariables = {
        OLLAMA_KEEP_ALIVE = "5m";
      };
    };
    services.open-webui = {
      enable = true;
      package = open-webui;
      port = 3000; # or any free port
      host = "127.0.0.1"; # only local
      environment = {
        OLLAMA_BASE_URL = "http://127.0.0.1:11434";
        WEBUI_AUTH = "True"; # set to "False" if you want no login
      };
    };

    # The CLI already ships in the service package (cfg.package, set above).
    # Listing `ollama` here too would put a second bin/ollama (cpu build vs the
    # cuda build) in the system profile; system-path's buildEnv ignores collisions,
    # so the two would silently shadow each other.
    environment.systemPackages = with pkgs; [
      oterm
    ];

    systemd.services.ollama.wantedBy = pkgs.lib.mkForce [ ];
  };
}
