#!/bin/sh
# Website gallery. Serves the repo root and opens nothing automatically: visit the printed URL.
# Needs only python3. (Opening examples/website/index.html directly also works; fonts need internet either way.)
cd "$(dirname "$0")" && echo "Open http://localhost:8000/examples/website/index.html" && python3 -m http.server 8000
