#!/bin/sh
# A clean-room Haskell consumer (ECOSYS-04): pack the source archive, unpack it somewhere else, and build and run a project
# that depends on nothing but the unpacked archive, exactly as a user's project would. It then checks the program's output
# against the strict DTCG export, which is a different artefact rendered from the same canon.
#   scripts/test-consumer.sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$root"
cabal sdist --output-directory "$work/sdist" -v0
mkdir "$work/pkg"
tar -xzf "$work"/sdist/rasika-theme-*.tar.gz -C "$work/pkg" --strip-components=1
mkdir "$work/app"
cp "$root"/fixtures/haskell-consumer/consumer.cabal "$root"/fixtures/haskell-consumer/Main.hs "$work/app/"
printf 'packages: app, pkg\n' > "$work/cabal.project"
cd "$work"
cabal build exe:consumer -v0
got=$(cabal run -v0 exe:consumer)
want=$(python3 - "$work/pkg/dtcg/rasika.dark.tokens.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
def tok(path):
    n = d
    for p in path.split('.'): n = n[p]
    return n
t = tok('semantic.error')
while isinstance(t['$value'], str): t = tok(t['$value'][1:-1])
print(t['$value']['hex'].upper())
print('sent')
print('refused')
PY
)
if [ "$got" = "$want" ]; then echo "ok    the consumer builds from the archive alone and agrees with the DTCG export"; else
  echo "FAIL  consumer output differs"; echo "--- got"; echo "$got"; echo "--- want"; echo "$want"; exit 1; fi
