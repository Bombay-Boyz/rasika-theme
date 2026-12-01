#!/bin/sh
# A clean source archive for hand-off or review: exactly the tracked files at a revision, with no .git directory, no
# node_modules, no build output and no editor droppings (everything untracked is absent by construction).
#   scripts/make-source-archive.sh [REVISION] [OUTPUT.zip]       defaults: HEAD, rasika-theme-<short-hash>.zip
set -eu
cd "$(dirname "$0")/.."
rev=${1:-HEAD}
out=${2:-rasika-theme-$(git rev-parse --short "$rev").zip}
git archive --format=zip --prefix=rasika-theme/ -o "$out" "$rev"
bad=$(unzip -Z1 "$out" | grep -E '(^|/)(\.git|node_modules|dist-newstyle)(/|$)' || true)
if [ -n "$bad" ]; then echo "make-source-archive: unwanted entries in $out:" >&2; echo "$bad" >&2; rm -f "$out"; exit 1; fi
echo "wrote $out ($(unzip -Z1 "$out" | wc -l) entries, no .git or node_modules)"
