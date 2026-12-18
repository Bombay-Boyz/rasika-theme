#!/bin/sh
# API documentation gate. Builds the Haddock for the library and fails if
#   1. any PUBLIC module (Rasika and Rasika.Terminal*, the modules docs/stability.md calls public) is under 100% documented, or
#   2. Haddock reports a broken reference ("is out of scope") or a markup parse error anywhere in the library.
# (Haddock's "could not find link destinations" warnings about GHC's own packages depend on whether base's docs are installed
# on the machine, so they are not a gate.)
#   scripts/check-docs-coverage.sh
set -u
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp); trap 'rm -f "$out"' EXIT
if ! cabal haddock lib:rasika-theme > "$out" 2>&1; then cat "$out"; echo "check-docs-coverage: haddock failed" >&2; exit 2; fi
bad=0
# lines look like:   88% ( 24 / 27) in 'Rasika.Terminal.Caps'
while IFS= read -r line; do
  mod=$(printf '%s' "$line" | sed -n "s/.* in '\(Rasika[A-Za-z.]*\)'.*/\1/p")
  case "$mod" in Rasika|Rasika.Terminal|Rasika.Terminal.*) ;; *) continue ;; esac
  pct=$(printf '%s' "$line" | sed -n 's/^ *\([0-9]*\)%.*/\1/p')
  [ "$pct" = "100" ] || { echo "not fully documented: $mod ($pct%)"; bad=1; }
done <<EOF2
$(grep -E "^ *[0-9]+% \(" "$out")
EOF2
if grep -E "is out of scope|parse error" "$out" > /dev/null; then grep -E "is out of scope|parse error" "$out"; bad=1; fi
[ "$bad" -eq 0 ] && echo "API documentation: every public module is 100% documented, no broken references" || exit 1
