{
  osConfig,
  pkgs,
  lib,
  ...
}:
{
  config = lib.mkIf osConfig.my.bettersoundcloud.enable {
    home.packages = [ pkgs.bettersoundcloud ];

    # appimageTools.wrapType2 produces a launcher, not desktop assets: without
    # this entry the app never shows up in the launcher or the app grid. The
    # icon is copied out of the AppImage by package.nix.
    xdg.desktopEntries.bettersoundcloud = {
      name = "BetterSoundCloud";
      genericName = "Music player";
      comment = "SoundCloud desktop client";
      exec = "bettersoundcloud";
      icon = "${pkgs.bettersoundcloud}/share/icons/hicolor/512x512/apps/bettersoundcloud.png";
      categories = [
        "AudioVideo"
        "Audio"
        "Music"
      ];
      terminal = false;
      # Matches the WM_CLASS the Electron shell sets (upstream ships the same).
      settings.StartupWMClass = "BetterSoundCloud";
    };
  };
}
