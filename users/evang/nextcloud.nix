{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Chrome app window for evang's Nextcloud. The instance URL comes from her
  # rclone config so the repo stays free of account details; only the
  # storage-share remote name is in git.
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
    remoteRoot = "Computer";
    folders = [
      "Pictures"
      "Opencode-Documents"
      "Documents"
      "Projects"
      "Downloads"
    ];
  };

  home = {
    packages = [
      nextcloudApp
      pkgs.google-chrome
    ];

    # Projects is not an XDG user directory, so create it for the upload.
    activation.createEvangProjects = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p "${config.home.homeDirectory}/Projects"
    '';

    file."Desktop/Nextcloud.desktop".source = desktopFile;
  };

  xdg.dataFile."applications/nextcloud.desktop".source = desktopFile;
}
