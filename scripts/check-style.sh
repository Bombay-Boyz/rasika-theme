#!/bin/sh
# Whitespace hygiene for every tracked text file: LF line endings, no tabs (in source), no trailing whitespace, a final newline.
# It enforces .editorconfig without a formatter, so it changes no code. Vendored files (conformance/schemas) are exempt: they
# are unmodified upstream copies.
#   scripts/check-style.sh
set -u
cd "$(dirname "$0")/.." || exit 1
bad=0
files=$(git ls-files | grep -vE '^conformance/schemas/|package-lock\.json$|\.(png|woff2|pdf|pptx|thmx|zip)$|^brand/|^site/' || true)
for f in $files; do
  [ -f "$f" ] || continue
  grep -Iq . "$f" 2>/dev/null || continue            # skip binary and empty files
  if grep -q "$(printf '\r')" "$f"; then echo "CRLF line endings: $f"; bad=1; fi
  case "$f" in
    *.hs|*.cabal|*.sh|*.mjs|*.yml|*.json) if grep -q "$(printf '\t')" "$f"; then echo "tab character: $f"; bad=1; fi ;;
  esac
  if grep -qE '[[:space:]]+$' "$f"; then echo "trailing whitespace: $f ($(grep -nE '[[:space:]]+$' "$f" | head -1 | cut -d: -f1))"; bad=1; fi
  if [ -n "$(tail -c1 "$f")" ]; then echo "no final newline: $f"; bad=1; fi
done
[ "$bad" -eq 0 ] && echo "style: clean" || { echo "style: problems found (see .editorconfig)"; exit 1; }
