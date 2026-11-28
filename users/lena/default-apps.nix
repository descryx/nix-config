{ config, ... }:
{
  # lena's per-user defaults. The owner's default-apps bundle points at thunar,
  # nvim, mpv and qbittorrent, which are not part of her profile; she uses
  # Dolphin, which Plasma provides.
  # Zen's own desktop entry does not claim application/pdf, so a wrapper entry
  # is needed for it to be a valid PDF handler. Hidden from the application
  # menu; Okular is still the alternative in "Open with".
  xdg.dataFile."applications/zen-pdf.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Zen Browser (PDF)
    Exec=${config.my.zen.package}/bin/zen --name zen %U
    Icon=zen
    MimeType=application/pdf;
    NoDisplay=true
    StartupNotify=true
    StartupWMClass=zen
    Terminal=false
    Categories=Network;WebBrowser;
  '';

  xdg.mimeApps = {
    enable = true;

    defaultApplications = {
      # Web
      "text/html" = "zen.desktop";
      "x-scheme-handler/http" = "zen.desktop";
      "x-scheme-handler/https" = "zen.desktop";
      "x-scheme-handler/about" = "zen.desktop";
      "x-scheme-handler/unknown" = "zen.desktop";

      # Files
      "inode/directory" = "org.kde.dolphin.desktop";
      "text/plain" = "org.kde.kate.desktop";

      # Documents
      "application/pdf" = "zen-pdf.desktop";
      "application/msword" = "libreoffice-writer.desktop";
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document" =
        "libreoffice-writer.desktop";
      "application/vnd.oasis.opendocument.text" = "libreoffice-writer.desktop";
      "application/vnd.ms-excel" = "libreoffice-calc.desktop";
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" = "libreoffice-calc.desktop";
      "application/vnd.oasis.opendocument.spreadsheet" = "libreoffice-calc.desktop";
      "application/vnd.ms-powerpoint" = "libreoffice-impress.desktop";
      "application/vnd.openxmlformats-officedocument.presentationml.presentation" =
        "libreoffice-impress.desktop";
      "application/vnd.oasis.opendocument.presentation" = "libreoffice-impress.desktop";

      # Images
      "image/png" = "org.kde.gwenview.desktop";
      "image/jpeg" = "org.kde.gwenview.desktop";
      "image/webp" = "org.kde.gwenview.desktop";
      "image/gif" = "org.kde.gwenview.desktop";
      "image/bmp" = "org.kde.gwenview.desktop";

      # Media
      "video/mp4" = "org.kde.haruna.desktop";
      "video/webm" = "org.kde.haruna.desktop";
      "video/x-matroska" = "org.kde.haruna.desktop";
      "audio/mpeg" = "org.kde.haruna.desktop";
      "audio/flac" = "org.kde.haruna.desktop";
      "audio/ogg" = "org.kde.haruna.desktop";

      # Archives
      "application/zip" = "org.kde.ark.desktop";
      "application/x-7z-compressed" = "org.kde.ark.desktop";
      "application/x-tar" = "org.kde.ark.desktop";
      "application/gzip" = "org.kde.ark.desktop";
    };
  };
}
