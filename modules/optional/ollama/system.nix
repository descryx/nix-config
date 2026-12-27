{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.my.ollama;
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
