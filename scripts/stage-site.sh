#!/bin/sh
# Assemble the deployable gallery into DEST: ONLY /css, /assets and /examples/website, laid out so the page's relative
# paths work. This is the single definition of "what the gallery needs": run-website.sh serves it locally, the Pages
# workflow publishes it, and smoke/server.mjs mirrors it. Nothing else from the repository (source, docs, .git, scripts)
# is ever copied, so it cannot be served.
#
#   scripts/stage-site.sh DEST        (DEST must not exist or must be empty)
set -eu
dest=${1:?usage: scripts/stage-site.sh DEST}
root=$(cd "$(dirname "$0")/.." && pwd)
if [ -e "$dest" ] && [ -n "$(ls -A "$dest" 2>/dev/null)" ]; then
  echo "stage-site: $dest exists and is not empty" >&2; exit 1
fi
mkdir -p "$dest/examples"
cp -R "$root/css" "$root/assets" "$dest/"
cp -R "$root/examples/website" "$dest/examples/"
printf '<meta http-equiv="refresh" content="0; url=examples/website/index.html">\n' > "$dest/index.html"
