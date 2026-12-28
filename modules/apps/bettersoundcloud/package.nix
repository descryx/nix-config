# BetterSoundCloud - prebuilt AppImage, wrapped.
#
# Why a wrapped release binary and not a source build: the app runs on a
# Castlabs Electron fork (for Widevine DRM) that is itself a prebuilt binary,
# and its Widevine CDM is downloaded from Google into the user profile on first
# launch. A from-source build would still need both of those, while adding a
# fragile npm/electron-vite build to maintain. The official AppImage is the
# exact artifact upstream tests and ships, and `hash` pins its bytes, so this is
# reproducible in the "same input, same output" sense, not the "rebuilt from
# source" sense.
#
# In-app updates are dead on purpose, and it is not a packaging bug:
# electron-updater wants to replace the running AppImage, while a Nix store
# path is read-only. If the update banner annoys you, turn its check off in
# Settings -> General.
#
# Updating: bump `version` and `hash` together -
#   nix store prefetch-file --hash-type sha256 <new AppImage url>
#   (new releases: https://github.com/AlirezaKJ/BetterSoundCloud/releases)
{
  lib,
  appimageTools,
  fetchurl,
}:

let
  pname = "bettersoundcloud";
  version = "0.9.0";

  src = fetchurl {
    url = "https://github.com/AlirezaKJ/BetterSoundCloud/releases/download/v${version}/BetterSoundCloud-${version}-linux-x86_64.AppImage";
    hash = "sha256-6ip4uhCB9zyKBsQlh4dJLU47vtUoXED4mOUEuEizFzE=";
  };

  # Extracted a second time by wrapType2 itself; this copy exists only so the
  # icon can be installed under the store's hicolor theme (wrapType2 produces a
  # launcher, not desktop assets).
  appimage = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm644 ${appimage}/usr/share/icons/hicolor/512x512/apps/bettersoundcloud.png \
      $out/share/icons/hicolor/512x512/apps/bettersoundcloud.png
  '';

  meta = {
    description = "SoundCloud desktop client with synced lyrics, scrobbling, themes and plugins";
    homepage = "https://github.com/AlirezaKJ/BetterSoundCloud";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "bettersoundcloud";
  };
}
