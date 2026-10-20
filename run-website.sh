#!/bin/sh
# Website gallery. Serves the repo root and opens nothing automatically: visit the printed URL.
# Needs only python3 and no network: the fonts are self-hosted (assets/fonts). Serve over http, as here; some browsers
# refuse to load fonts from file:// URLs, so opening index.html directly can fall back to system fonts.
cd "$(dirname "$0")" && echo "Open http://localhost:8000/examples/website/index.html" && python3 -m http.server 8000
