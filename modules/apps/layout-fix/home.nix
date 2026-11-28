{
  osConfig,
  pkgs,
  lib,
  ...
}:
{
  config = lib.mkIf osConfig.my.layoutFix.enable {
    home.packages = [ pkgs.layout-fix ];

    # Visible launcher as a fallback for the Ctrl+Alt+U hotkey. The command
    # hotkey itself is declared in users/lena/plasma.nix, because that is where
    # plasma-manager is imported.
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

    # Persistent dotool instance: the virtual keyboard is created once at login
    # instead of on every hotkey press. dotoolc writes to this FIFO.
    systemd.user.services.dotoold = {
      Unit = {
        Description = "dotool daemon for Layout-Fix";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        Environment = [ "DOTOOL_PIPE=%t/dotool-pipe" ];
        ExecStart = "${pkgs.dotool}/bin/dotoold";
        Restart = "on-failure";
        RestartSec = 2;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
