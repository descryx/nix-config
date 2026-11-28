{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.kde;
in
{
  config = lib.mkIf cfg.enable {
    services.desktopManager.plasma6.enable = true;

    # plasma6 turns these on with mkDefault; a daily-driver desktop does not need
    # a screen reader or the KMail/Kontact stack.
    services.orca.enable = false;

    programs = {
      xwayland.enable = true;
      # plasma6 enables the KMail/Kontact stack with mkDefault. Keep it off on
      # this desktop unless the kdePim feature explicitly turns it on (a plain
      # definition outranks this override); mkDefault false would collide with
      # plasma6's mkDefault true.
      kde-pim.enable = lib.mkOverride 500 false;

      # KDE's GTK bridge writes GTK settings through dconf.
      dconf.enable = true;
    };

    # Electron and Firefox-derived apps should use Wayland in a Plasma session.
    # Dolphin stays in the Plasma package set now that it is lena's file manager.
    environment = {
      sessionVariables = {
        NIXOS_OZONE_WL = "1";
        MOZ_ENABLE_WAYLAND = "1";
      };

      # The SDDM theme and Plasma's wallpaper picker use this package. Install it
      # explicitly so it cannot be garbage-collected while referenced only as a
      # string. print-manager is the KCM behind System Settings -> Printers; it
      # has to be on the system plugin path, where systemsettings looks for it.
      systemPackages = [
        pkgs.kdePackages.plasma-workspace-wallpapers
        pkgs.kdePackages.print-manager
      ];
    };

    # The SDDM theme asks for Cascadia Code; do not depend on another feature
    # having installed it.
    fonts.packages = [ pkgs.cascadia-code ];

    assertions = [
      {
        assertion = config.services.displayManager.sddm.enable;
        message = "my.kde.enable needs my.sddm.enable (or another display manager).";
      }
    ];
  };
}
