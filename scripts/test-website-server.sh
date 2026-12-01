#!/bin/sh
# Regression test for run-website.sh (SEC-01): it listens on loopback only, serves the gallery with every asset it
# needs, and answers 404 for anything else in the repository (source, docs, .git, the cabal file, path traversal).
#   scripts/test-website-server.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
port=${PORT:-18765}
failures=0
ok() { echo "ok    $1"; }
bad() { echo "FAIL  $1"; failures=$((failures + 1)); }
PORT=$port "$root/run-website.sh" >/dev/null 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null; wait $pid 2>/dev/null' EXIT
i=0; until curl -s -o /dev/null "http://127.0.0.1:$port/" || [ $i -ge 50 ]; do i=$((i + 1)); sleep 0.1; done
code() { curl -s -o /dev/null -w '%{http_code}' --path-as-is "http://127.0.0.1:$port$1"; }
for p in /examples/website/index.html /css/rasika.css /css/dark.css /assets/mark/rasika-mark.png /assets/fonts/figtree-latin-400-normal.woff2 /assets/icons/sprite.svg; do
  [ "$(code "$p")" = 200 ] && ok "served: $p" || bad "gallery asset not served: $p"
done
for p in /README.md /rasika-theme.cabal /src/Rasika.hs /app/Generate.hs /docs/integration.md /.git/config /run-website.sh /scripts/stage-site.sh /smoke/package.json /tokens/color.json /../README.md /%2e%2e/README.md /css/../README.md; do
  [ "$(code "$p")" = 404 ] && ok "not served: $p" || bad "outside the gallery root but answered: $p ($(code "$p"))"
done
if command -v ss >/dev/null 2>&1; then
  listeners=$(ss -ltn "sport = :$port" | awk 'NR>1 {print $4}')
  case "$listeners" in
    "127.0.0.1:$port") ok "listens on 127.0.0.1 only" ;;
    *) bad "unexpected listen address(es): $listeners" ;;
  esac
else echo "skip  listen-address check (ss not installed)"; fi
[ "$failures" -eq 0 ] && echo "all website server checks pass" || { echo "$failures failure(s)"; exit 1; }
