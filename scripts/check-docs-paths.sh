#!/usr/bin/env bash
#
# check-docs-paths — fail when documentation points at a repo path that is gone.
#
# The docs name files all over this repo (`modules/...`, `hosts/...`,
# `scripts/...`), and a rename in code silently rots every mention of it. This
# turns that into a failed commit instead.
#
# Sources scanned: README.md, AGENTS.md and docs/*.md. Vendored markdown inside
# modules/ (the opencode skill trees) is deliberately out of scope.
#
# Three candidate shapes are checked:
#   `modules/desktop/niri/`        - backticked path
#   <img src="screenshots/x.png">  - image reference
#   [text](docs/COMMANDS.md#foo)   - link target, anchor stripped
#
# Skipped on purpose: placeholders (contain <, >, *, {, }, $, ~, spaces), URLs,
# home paths and anything not starting with a repo directory.
#
# Usage:
#   scripts/check-docs-paths.sh
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(dirname "$script_dir")"
cd "$repo_root"

shopt -s nullglob
docs=(README.md AGENTS.md docs/*.md)

# Print one candidate path per line for the given file.
candidates() {
  {
    grep -hoE '`[^`]*`' "$1" | tr -d '`'
    grep -hoE 'src="[^"]*"' "$1" | sed 's/^src="//; s/"$//'
    grep -hoE '\]\([^)]*\)' "$1" | sed 's/^](//; s/)$//'
  } |
    sed 's/#.*$//' |
    grep -E '^(\./)?(modules|hosts|users|scripts|docs|lib|wallpapers|screenshots)/' |
    grep -vE '[<>*{}$~ ]' ||
    true
}

failed=0
checked=0

for doc in "${docs[@]}"; do
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    checked=$((checked + 1))
    # -e covers files and directories; trailing slashes are fine.
    if [ ! -e "$path" ]; then
      printf 'check-docs-paths: %s mentions a missing path: %s\n' "$doc" "$path" >&2
      failed=1
    fi
  done < <(candidates "$doc")
done

if [ "$failed" -ne 0 ]; then
  echo "check-docs-paths: fix the paths above or move the files back" >&2
  exit 1
fi

printf 'check-docs-paths: %d path(s) in %d doc(s) ok\n' "$checked" "${#docs[@]}"
