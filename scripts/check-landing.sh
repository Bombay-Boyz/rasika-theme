#!/bin/sh
# The landing page is deployed on its own (index.html, favicon.ico and fonts/), so it must make no third-party request and
# every font it names must be present and match its checksum. Usage: scripts/check-landing.sh   (from anywhere)
set -eu
cd "$(dirname "$0")/../site/landing"
if grep -Eq 'googleapis|gstatic|@import|https?://[^"'"'"' )]*\.(woff2?|css)' index.html; then
  echo "landing page requests a third-party font or stylesheet" >&2; exit 1
fi
missing=0
for f in $(grep -o 'url("fonts/[^"]*")' index.html | sed 's/url("//; s/")//' | sort -u); do
  [ -f "$f" ] || { echo "missing: $f" >&2; missing=1; }
done
[ "$missing" = 0 ] || exit 1
if command -v sha256sum >/dev/null 2>&1; then (cd fonts && sha256sum -c --quiet SHA256SUMS); else (cd fonts && shasum -a 256 -c SHA256SUMS >/dev/null); fi   # macOS has shasum, not sha256sum
echo "landing page is self-contained"
