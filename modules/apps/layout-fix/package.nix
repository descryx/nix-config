{
  lib,
  symlinkJoin,
  writeShellApplication,
  python3,
  wl-clipboard,
  libnotify,
  dotool,
  systemd,
}:

let
  # Wrong-layout text converter, used from the Plasma command hotkey and from
  # the visible application-menu entry (see this folder's home.nix).
  converter = writeShellApplication {
    name = "layout-fix";
    runtimeInputs = [
      python3
      wl-clipboard
      libnotify
      dotool
    ];
    text = ''
      exec python3 ${./layout-fix.py} "$@"
    '';
  };

  # Toggles the spare us layout through KWin's D-Bus interface.
  spare = writeShellApplication {
    name = "layout-us";
    runtimeInputs = [
      systemd
      libnotify
    ];
    text = builtins.readFile ./layout-us.sh;
  };
in
symlinkJoin {
  name = "layout-fix";
  paths = [
    converter
    spare
  ];

  meta = {
    description = "Convert text typed in the wrong German/Russian keyboard layout";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
