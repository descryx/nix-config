{
  osConfig,
  pkgs,
  lib,
  ...
}:
{
  config = lib.mkIf osConfig.my.layoutFix.enable {
    home.packages = [ pkgs.layout-fix ];

    # Visible launcher as a fallback for the Ctrl+Alt+U hotkey. The two command
    # hotkeys themselves are declared in users/lena/plasma.nix, because that is
    # where plasma-manager is imported.
    xdg.dataFile."applications/layout-fix.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Layout-Fix
      Comment=Markierten oder kopierten Text zwischen Deutsch und Russisch umwandeln
      Exec=${pkgs.layout-fix}/bin/layout-fix
      Icon=input-keyboard
      Terminal=false
      Categories=Utility;
      StartupNotify=false
    '';
  };
}
