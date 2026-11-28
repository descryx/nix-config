#!/usr/bin/env bash
# Toggle the spare "us" keyboard layout on and off for descryx.
#
# KDE Plasma exposes the layout switcher on D-Bus; index 2 is "us" because
# users/lena/plasma.nix keeps LayoutList=de,ru,us and LayoutLoopCount=2, so the
# normal Alt+Shift cycle only reaches de and ru. The previous layout is saved so
# a second press returns there instead of guessing.
set -o errexit
set -o nounset
set -o pipefail

state="${XDG_RUNTIME_DIR:-/tmp}/layout-us-prev"

fail() {
  notify-send -a "Layout-Hilfe" -t 3000 "Layout-Hilfe" "$1" || true
  exit 1
}

if ! out="$(busctl --user call org.kde.keyboard /Layouts org.kde.keyboard getLayout 2>/dev/null)"; then
  fail "Tastatur-Layoutdienst nicht erreichbar"
fi
current="${out##* }"

case "$current" in
  2)
    previous=0
    if [ -r "$state" ]; then
      previous="$(<"$state")"
    fi
    case "$previous" in
      0 | 1) ;;
      *) previous=0 ;;
    esac
    if ! busctl --user call org.kde.keyboard /Layouts org.kde.keyboard setLayout u "$previous" >/dev/null; then
      fail "Layout konnte nicht zurückgeschaltet werden"
    fi
    ;;
  0 | 1)
    printf '%s\n' "$current" >"$state"
    if ! busctl --user call org.kde.keyboard /Layouts org.kde.keyboard setLayout u 2 >/dev/null; then
      fail "US-Layout konnte nicht aktiviert werden"
    fi
    ;;
  *)
    fail "Aktuelles Layout unbekannt"
    ;;
esac
