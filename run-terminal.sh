#!/bin/sh
# Terminal demo. Usage: ./run-terminal.sh [light]   (needs GHC >= 9.4 and cabal; a true-colour terminal looks best)
cd "$(dirname "$0")" && COLORTERM="${COLORTERM:-truecolor}" cabal run -v0 rasika-editor-demo -- "$@"
