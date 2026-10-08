#!/bin/sh
# Terminal demo. Usage: ./run-terminal.sh [light] [--depth=true|256|16|none] [--curly=on|off] [--osc]
# Needs GHC >= 9.4 and cabal. A true-colour terminal looks best; the flags preview graceful degradation.
cd "$(dirname "$0")" && cabal run -v0 rasika-editor-demo -- "$@"
