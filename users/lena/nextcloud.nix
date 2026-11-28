{ pkgs, ... }:
{
  my.nextcloudUpload = {
    enable = true;
    remoteRoot = "Computers/Vivobook";
    folders = [ "Documents" ];
  };

  # Dolphin thumbnails for video, PDF and extra image formats. These are the
  # KDE thumbnailers (KIO plugins), not the Thunar/Tumbler stack. The old
  # Xfconf "thumbnail mode" setting disappeared with Thunar.
  home.packages = with pkgs; [
    kdePackages.ffmpegthumbs
    kdePackages.kdegraphics-thumbnailers
    kdePackages.kimageformats
  ];
}
