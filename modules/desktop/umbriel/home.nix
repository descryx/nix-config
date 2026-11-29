{
  config,
  local,
  osConfig,
  pkgs,
  lib,
  ...
}:
{
  config = lib.mkIf osConfig.my.umbriel.enable {
    # Umbriel live-reloads config.toml and its includes. An out-of-store symlink
    # keeps edits in the repo live, the same pattern as modules/desktop/niri.
    home.file.".config/umbriel".source =
      config.lib.file.mkOutOfStoreSymlink "${local.flakeDir}/modules/desktop/umbriel/config/umbriel";

    # Runtime toggle for the mouse-friendly layout. It has to be a live command,
    # not a Nix option: a presentation cannot wait for a rebuild, and Nix cannot
    # change a running compositor anyway. mode.sh is deliberately not a module
    # file, so lib/modules.nix never imports it.
    home.packages = [
      (pkgs.writeShellApplication {
        name = "umbriel-mode";
        runtimeInputs = [ pkgs.jq ];
        text = builtins.readFile ./mode.sh;
      })
    ];
  };
}
