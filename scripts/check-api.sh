#!/bin/sh
# Public API snapshot (API-01). Records what every exposed module of the main library exports, so an accidental change
# to the public surface fails CI and an intended one shows up in review as a diff of api/rasika-theme.api.
#
#   scripts/check-api.sh            fail if the API differs from the snapshot
#   scripts/check-api.sh --update   rewrite the snapshot (commit it, and say why in CHANGELOG.md)
#
# The text comes from GHC's own :browse, whose layout is specific to a compiler version, so the snapshot is pinned to
# the version in its first line; under any other GHC this script says so and exits 0 (the pinned CI job is the gate).
set -eu
cd "$(dirname "$0")/.."
snap=api/rasika-theme.api
ghc_version=$(ghc --numeric-version)
modules=$(awk '/^library$/ {l=1; next} /^[a-z]/ && !/^library$/ {if (l) exit} l && /exposed-modules:/ {e=1; next} l && e && /^    [A-Z]/ {print $1; next} l && e && !/^    / {e=0}' rasika-theme.cabal)
[ -n "$modules" ] || { echo "check-api: found no exposed modules in rasika-theme.cabal" >&2; exit 2; }
render() {
  echo "-- GHC $ghc_version"
  for m in $modules; do
    echo; echo "-- module $m"
    printf ':browse %s\n' "$m" | cabal repl -v0 --offline lib:rasika-theme 2>&1 | sed -e 's/[[:space:]]*$//' -e 's/[A-Za-z0-9_]*-[0-9][0-9.]*://g'
  done
}
if [ "${1:-}" = "--update" ]; then render > "$snap"; echo "wrote $snap ($(wc -l < "$snap") lines, GHC $ghc_version)"; exit 0; fi
[ -f "$snap" ] || { echo "check-api: $snap is missing; run scripts/check-api.sh --update" >&2; exit 1; }
pinned=$(head -1 "$snap" | sed 's/^-- GHC //')
if [ "$pinned" != "$ghc_version" ]; then echo "check-api: snapshot is for GHC $pinned, this is GHC $ghc_version: skipped"; exit 0; fi
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
render > "$tmp"
if diff -u "$snap" "$tmp" > "$tmp.diff"; then echo "public API matches $snap"; rm -f "$tmp.diff"; else
  cat "$tmp.diff"; rm -f "$tmp.diff"
  echo "check-api: the public API changed. If intended: scripts/check-api.sh --update, commit, and note it in CHANGELOG.md" >&2; exit 1
fi
