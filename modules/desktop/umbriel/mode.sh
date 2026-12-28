#!/usr/bin/env bash
#
# umbriel-mode - flip the running Umbriel session between this config's
# keyboard-driven setup and a mouse-friendly one.
#
# The compositor side is runtime state only: `umbriel config set` keeps the
# override in memory, it survives config reloads, and it disappears when
# Umbriel exits. Nothing here edits config/umbriel/*.toml, so the scrolling
# setup stays the on-disk default and is back after a logout. The dock is
# Noctalia's own setting in ~/.local/state/noctalia/settings.toml, which is
# why it is the one part that outlives the session.
#
# Decorations are not toggled here: the window rules in window-rules.toml turn
# title bars on whenever a workspace uses the stacking layout and on floating
# windows in any layout.
#
# Usage: umbriel-mode [mouse|keys|toggle|status|sync-bars|float-finish [width height]]

set -euo pipefail

die() {
  printf 'umbriel-mode: %s\n' "$*" >&2
  exit 1
}

# `sync-bars` also runs from Noctalia's started hook under niri, where there is
# no Umbriel socket, so only the session actions require it.
if [ "${1:-toggle}" != "sync-bars" ]; then
  # Use the session's own CLI. A store copy from the flake could be a different
  # version and would talk to a different socket.
  command -v umbriel >/dev/null 2>&1 ||
    die "umbriel is not on PATH"

  # Without the socket the overrides would go to another compositor instance, or
  # fail with a socket error that says nothing useful.
  [ -n "${UMBRIEL_SOCKET:-}" ] || die "no Umbriel session (UMBRIEL_SOCKET is unset)"
fi

has_noctalia() {
  command -v noctalia >/dev/null 2>&1
}

notify() {
  has_noctalia || return 0
  noctalia msg notification-show "$@" >/dev/null 2>&1 || true
}

# Bar visibility has to be config state, not `bar-hide`: that only changes the
# running instances, so the hook races bar creation at login and any bar
# recreation shows the wrong one again. `enabled` is persistent, survives
# reloads, and a disabled bar is never instantiated.
set_bars() { # mouse|keys
  has_noctalia || return 0
  case "$1" in
    mouse)
      # Enable first, then remove the thin bar: at worst both exist for a moment.
      noctalia msg config-set bar.Mouse.enabled true >/dev/null || true
      noctalia msg config-set bar.default.enabled false >/dev/null || true
      ;;
    keys)
      noctalia msg config-set bar.default.enabled true >/dev/null || true
      noctalia msg config-set bar.Mouse.enabled false >/dev/null || true
      ;;
  esac
}

# Startup and Noctalia restarts follow the compositor's actual layout instead of
# assuming keyboard mode. No Umbriel socket (niri, TTY) means keyboard bars.
sync_bars() {
  local mode="keys"
  if command -v umbriel >/dev/null 2>&1 && [ -n "${UMBRIEL_SOCKET:-}" ]; then
    [ "$(umbriel config get layout.mode 2>/dev/null)" = "stacking" ] && mode="mouse"
  fi
  set_bars "$mode"
}

is_mouse_mode() {
  [ "$(umbriel config get layout.mode)" = "stacking" ]
}

# Umbriel draws the server-side title bar above the content origin, but the
# tiled-to-floating conversion clamps the content to the usable area without
# that offset. A full-height window, or one with a remembered top position,
# therefore comes back with its whole title bar behind the Noctalia bar. Only
# that conversion is affected: dragging, drop zones, maximize and new windows
# already respect the bar.
#
# `window-move-to` goes through the path that keeps the bar reachable, so
# moving such a window to y=0 lands its content at usable.y + bar height and
# remembers that corrected position. Prints how many windows it moved.
repair_title_bars() {
  local height count=0
  height="$(umbriel config get appearance.title_bar.height)" || return 0
  [[ $height =~ ^[0-9]+$ ]] || return 0
  while IFS=$'\t' read -r id x; do
    [ -n "$id" ] || continue
    if umbriel msg window-move-to top_left "$x" 0 --window "$id" >/dev/null 2>&1; then
      count=$((count + 1))
    fi
  done < <(
    jq -nr \
      --argjson w "$(umbriel windows --json)" \
      --argjson o "$(umbriel outputs --json)" \
      --argjson h "$height" '
        ($o | map({ key: .name, value: .usable_area }) | from_entries) as $usable
        | $w[]
        | select(.floating and .title_bar)
        | . as $win
        | $usable[$win.output] as $area
        | select($area != null and $win.y < $area.y + $h)
        | [$win.id, ($win.x - $area.x)]
        | @tsv
      '
  )
  printf '%s' "$count"
}

mouse_mode() {
  set_bars mouse
  if has_noctalia; then
    # The dock is not part of this mode. dock-hide also clears a stale override
    # saved by an earlier mouse-mode run.
    noctalia msg dock-hide >/dev/null || true
  fi
  umbriel config set layout.mode "'stacking'"
  # Click to focus and raise, like a traditional desktop.
  umbriel config set input.focus.follows_mouse "'off'"
  repair_title_bars >/dev/null
  notify "Mouse mode"
}

keyboard_mode() {
  # Bars first: the re-tile below then uses the final usable area.
  set_bars keys
  # `config unset` exits nonzero when the key has no override, which is exactly
  # the state after a fresh login.
  umbriel config unset layout.mode 2>/dev/null || true
  umbriel config unset input.focus.follows_mouse 2>/dev/null || true
  if has_noctalia; then
    noctalia msg dock-hide >/dev/null || true
  fi
  notify "Keyboard mode"
}

status() {
  local layout focus dock
  layout="$(umbriel config get layout.mode)"
  focus="$(umbriel config get input.focus.follows_mouse)"
  printf 'layout: %s\n' "$layout"
  printf 'focus: %s\n' "$focus"
  if has_noctalia; then
    dock="$(noctalia msg config-get dock.enabled 2>/dev/null || printf 'unknown')"
    printf 'dock: %s\n' "$dock"
  fi
}

# Called on Mod+O release, after window-toggle-floating. When the focused
# window is now floating, size its content to WxH pixels and center it on the
# output's usable area. If the toggle tiled the window instead, there is
# nothing to do.
#
# Umbriel 1.1.0 has no absolute floating-size action; set-primary/secondary-
# extent take fractions, which Workspace::setFocusedWidth/Height apply to
# floating views as fractions of the usable area. The size arrives through an
# async configure and window-center reads committed geometry, so wait briefly
# for the committed size to change before centering.
float_finish() {
  local width="${1:-1280}" height="${2:-720}"
  local info output usable uw uh wf hf before_w before_h w h
  info="$(umbriel focused-window --json 2>/dev/null)" || return 0
  [ "$(jq -r '.floating // false' <<<"$info")" = "true" ] || return 0
  output="$(jq -r '.output // empty' <<<"$info")"
  usable="$(umbriel outputs --json | jq -c --arg o "$output" \
    '[.[] | select(.name == $o) | .usable_area][0] // empty')"
  [ -n "$usable" ] || return 0
  uw="$(jq -r '.width' <<<"$usable")"
  uh="$(jq -r '.height' <<<"$usable")"
  [ "$uw" -gt 0 ] && [ "$uh" -gt 0 ] || return 0
  wf="$(jq -nr --argjson w "$width" --argjson u "$uw" \
    '($w / $u) | if . > 1 then 1 elif . < 0.1 then 0.1 else . end')"
  hf="$(jq -nr --argjson h "$height" --argjson u "$uh" \
    '($h / $u) | if . > 1 then 1 elif . < 0.1 then 0.1 else . end')"
  before_w="$(jq -r '.w' <<<"$info")"
  before_h="$(jq -r '.h' <<<"$info")"
  umbriel msg window-set-primary-extent "$wf" >/dev/null 2>&1 || return 0
  umbriel msg window-set-secondary-extent "$hf" >/dev/null 2>&1 || return 0
  if [ "$before_w" != "$width" ] || [ "$before_h" != "$height" ]; then
    local waited=0
    while [ "$waited" -lt 25 ]; do
      sleep 0.02
      waited=$((waited + 1))
      info="$(umbriel focused-window --json 2>/dev/null)" || break
      [ "$(jq -r '.floating // false' <<<"$info")" = "true" ] || return 0
      w="$(jq -r '.w' <<<"$info")"
      h="$(jq -r '.h' <<<"$info")"
      if [ "$w" != "$before_w" ] || [ "$h" != "$before_h" ]; then break; fi
    done
  fi
  umbriel msg window-center >/dev/null 2>&1 || true
}

case "${1:-toggle}" in
  mouse | on) mouse_mode ;;
  keys | off | normal) keyboard_mode ;;
  sync-bars) sync_bars ;;
  float-finish) float_finish "${2:-1280}" "${3:-720}" ;;
  toggle)
    if is_mouse_mode; then
      keyboard_mode
    else
      mouse_mode
    fi
    ;;
  status) status ;;
  *) die "usage: umbriel-mode [mouse|keys|toggle|status|sync-bars|float-finish [width height]]" ;;
esac
