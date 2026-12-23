{
  config,
  local,
  osConfig,
  pkgs,
  lib,
  ...
}:
{
  options.my.easyeffects.manageConfig = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Link the owner's tracked Easy Effects config into ~/.config/easyeffects.
      Set to false for a user that should keep the app's own generated config.
    '';
  };

  config = lib.mkIf osConfig.my.easyeffects.enable {
    services.easyeffects.enable = true;

    # LV2 plugins the Easy Effects config/presets rely on.
    home.packages = with pkgs; [
      mda_lv2
      calf
      lsp-plugins
      zam-plugins
    ];

    home.file = lib.mkIf config.my.easyeffects.manageConfig {
      ".config/easyeffects".source =
        config.lib.file.mkOutOfStoreSymlink "${local.flakeDir}/modules/apps/easyeffects/config";
    };
  };
}
