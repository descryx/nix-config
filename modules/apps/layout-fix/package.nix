{
  lib,
  writeShellApplication,
  python3,
  wl-clipboard,
  libnotify,
  dotool,
  systemd,
}:

# Wrong-layout text converter, used from the Plasma command hotkey and from the
# visible application-menu entry (see this folder's home.nix).
writeShellApplication {
  name = "layout-fix";
  runtimeInputs = [
    python3
    wl-clipboard
    libnotify
    dotool
    systemd
  ];
  text = ''
    exec python3 ${./layout-fix.py} "$@"
  '';

  meta = {
    description = "Convert text typed in the wrong German/Russian keyboard layout";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
