{ pkgs, ... }:
let
  # Chrome app window for lena's Nextcloud, like the owner's SoundCloud app.
  # The instance URL comes from her rclone config so the repo stays free of
  # Nextcloud account details; only the storage-share remote name is in git.
  nextcloudApp = pkgs.writeShellApplication {
    name = "nextcloud-app";
    runtimeInputs = [
      pkgs.gawk
      pkgs.google-chrome
    ];
    text = ''
      set -euo pipefail

      config="$HOME/.config/rclone/rclone.conf"
      if [ ! -f "$config" ]; then
        echo "nextcloud-app: $config is missing" >&2
        exit 1
      fi

      url=$(awk '
        /^\[/ { active = ($0 == "[storage-share]"); next }
        active && $1 == "url" {
          sub(/^[^=]*=[[:space:]]*/, "")
          sub(/[[:space:]]+$/, "")
          print
          exit
        }
      ' "$config")

      case "$url" in
        */remote.php/dav/files/*)
          base="''${url%%/remote.php/dav/files/*}"
          ;;
        *)
          echo "nextcloud-app: no Nextcloud files URL for storage-share in $config" >&2
          exit 1
          ;;
      esac

      exec google-chrome --app="$base" "$@"
    '';
  };

  desktopFile = pkgs.writeTextFile {
    name = "nextcloud.desktop";
    executable = true;
    text = ''
      [Desktop Entry]
      Type=Application
      Name=Nextcloud
      GenericName=Cloud Storage
      Comment=Nextcloud im Browser öffnen
      Exec=${nextcloudApp}/bin/nextcloud-app
      Icon=folder-remote
      Terminal=false
      Categories=Network;Utility;
      StartupNotify=true
    '';
  };
in
{
  my.nextcloudUpload = {
    enable = true;
    remoteRoot = "Computers/Vivobook";
    folders = [ "Documents" ];
  };

  # Dolphin thumbnails for video, PDF and extra image formats. These are the
  # KDE thumbnailers (KIO plugins), not the Thunar/Tumbler stack. The old
  # Xfconf "thumbnail mode" setting disappeared with Thunar.
  home.packages = [
    nextcloudApp
  ]
  ++ (with pkgs; [
    google-chrome
    kdePackages.ffmpegthumbs
    kdePackages.kdegraphics-thumbnailers
    kdePackages.kimageformats
  ]);

  xdg.dataFile."applications/nextcloud.desktop".source = desktopFile;
  home.file."Desktop/Nextcloud.desktop".source = desktopFile;
}
