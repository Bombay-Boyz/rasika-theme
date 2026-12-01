#!/bin/sh
# Website gallery. Serves ONLY the gallery's own files (css/, assets/, examples/website/), staged by
# scripts/stage-site.sh, and listens on the loopback interface only: nothing else in the repository is reachable, and
# no other machine can connect. Needs python3 and no network (the fonts are self-hosted, assets/fonts). Serve over http
# as here: some browsers refuse fonts from file:// URLs.
#
#   ./run-website.sh            # http://127.0.0.1:8000/examples/website/index.html
#   PORT=9000 ./run-website.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
port=${PORT:-8000}
site=$(mktemp -d)
trap 'rm -rf "$site"' EXIT INT TERM
rmdir "$site"
"$here/scripts/stage-site.sh" "$site"
echo "Open http://127.0.0.1:$port/examples/website/index.html   (Ctrl-C to stop)"
exec python3 -m http.server "$port" --bind 127.0.0.1 --directory "$site"
