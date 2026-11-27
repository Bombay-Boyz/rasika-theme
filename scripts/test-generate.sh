#!/usr/bin/env bash
# Failure-path tests for `rasika-generate`: a missing file, drift, an unreadable file and a missing template must each
# exit non-zero with a clear, typed message (never an unstructured exception), and a pristine tree must pass. The WRITE
# mode is tested too: a bad template (invalid UTF-8, a missing marker) must be refused BEFORE anything is written, so
# no generated file is ever left truncated or half expanded; a CRLF template must render exactly like an LF one; and no
# temporary file may be left behind.
#
#   scripts/test-generate.sh "$(cabal list-bin rasika-generate)"
#
# Runs against a scratch copy of the generated inputs, so it never touches the working tree. "Unreadable" is a file
# that is not valid UTF-8: unlike chmod 000 it also fails when run as root (some CI containers are).
set -u

gen=${1:?usage: scripts/test-generate.sh PATH-TO-rasika-generate}
gen=$(cd "$(dirname "$gen")" && pwd)/$(basename "$gen")
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

fresh() {
  rm -rf "$tmp/t" && mkdir "$tmp/t"
  (cd "$root" && cp -R tokens themes css assets docs examples "$tmp/t"/)
}

# expect NAME WANT_STATUS (0|nonzero) MESSAGE_REGEX
expect() {
  local name=$1 want=$2 pattern=$3 out status
  out=$(cd "$tmp/t" && "$gen" --check 2>&1)
  status=$?
  if [ "$want" = 0 ] && [ "$status" -ne 0 ]; then
    echo "FAIL  $name: expected success, got exit $status: $out"; failures=$((failures + 1)); return
  fi
  if [ "$want" != 0 ] && [ "$status" -eq 0 ]; then
    echo "FAIL  $name: expected a non-zero exit, got 0"; failures=$((failures + 1)); return
  fi
  if [ -n "$pattern" ] && ! printf '%s' "$out" | grep -Eq "$pattern"; then
    echo "FAIL  $name: message did not match /$pattern/: $out"; failures=$((failures + 1)); return
  fi
  if printf '%s' "$out" | grep -Eq 'rasika-generate: |Exception|user error'; then
    echo "FAIL  $name: an unstructured exception escaped: $out"; failures=$((failures + 1)); return
  fi
  echo "ok    $name"
}

fresh;                                                                   expect "pristine tree passes"  0 ''
fresh; rm "$tmp/t/css/rasika.css";                                       expect "missing generated file" nz '^generated files are out of date .*css/rasika\.css'
fresh; echo drift >> "$tmp/t/tokens/color.json";                         expect "drifted generated file" nz '^generated files are out of date .*tokens/color\.json'
fresh; printf '\377\376\375' > "$tmp/t/themes/dark.json";                expect "unreadable generated file" nz '^cannot read themes/dark\.json: '
fresh; rm "$tmp/t/examples/website/index.template.html";                 expect "missing template" nz '^cannot read examples/website/index\.template\.html: '

# expect_write NAME WANT_STATUS (0|nz) MESSAGE_REGEX: run the generator in WRITE mode, then require that every
# generated file is byte-identical to the pristine tree (WANT 0, e.g. a CRLF template) or untouched (WANT nz).
expect_write() {
  local name=$1 want=$2 pattern=$3 out status
  out=$(cd "$tmp/t" && "$gen" 2>&1)
  status=$?
  if [ "$want" = 0 ] && [ "$status" -ne 0 ]; then echo "FAIL  $name: expected success, got exit $status: $out"; failures=$((failures + 1)); return; fi
  if [ "$want" != 0 ] && [ "$status" -eq 0 ]; then echo "FAIL  $name: expected a non-zero exit, got 0"; failures=$((failures + 1)); return; fi
  if [ -n "$pattern" ] && ! printf '%s' "$out" | grep -Eq "$pattern"; then echo "FAIL  $name: message did not match /$pattern/: $out"; failures=$((failures + 1)); return; fi
  if printf '%s' "$out" | grep -Eq 'rasika-generate: |Exception|user error'; then echo "FAIL  $name: an unstructured exception escaped: $out"; failures=$((failures + 1)); return; fi
  if ! diff -rq "$root/css" "$tmp/t/css" >/dev/null || ! cmp -s "$root/examples/website/index.html" "$tmp/t/examples/website/index.html" || ! diff -rq "$root/tokens" "$tmp/t/tokens" >/dev/null; then
    echo "FAIL  $name: a generated file differs from the pristine tree (truncated or half written?)"; failures=$((failures + 1)); return
  fi
  if [ -n "$(find "$tmp/t" -name '*.rasika-tmp')" ]; then echo "FAIL  $name: a temporary file was left behind"; failures=$((failures + 1)); return; fi
  echo "ok    $name"
}

tpl=examples/website/index.template.html
fresh; printf '\377\376' >> "$tmp/t/$tpl";                               expect_write "write: invalid UTF-8 template is refused, nothing truncated" nz '^cannot read examples/website/index\.template\.html: '
fresh; sed -i 's/$/\r/' "$tmp/t/$tpl";                                   expect_write "write: CRLF template renders like an LF one" 0 ''
fresh; sed -i 's/$/\r/' "$tmp/t/$tpl";                                   expect "check: CRLF template matches the committed output" 0 ''
fresh; sed -i '0,/<!--@colours-->/s///' "$tmp/t/$tpl";                   expect_write "write: a missing marker is refused" nz 'marker missing from the template'
fresh; sed -i '0,/<!--@colours-->/s//<!--@colors-->/' "$tmp/t/$tpl";    expect "check: a misspelt marker is refused" nz 'unknown marker'
fresh;                                                                   expect_write "write: a pristine tree regenerates identically" 0 '^generated$'

[ "$failures" -eq 0 ] && echo "all generator failure paths behave" || { echo "$failures failure(s)"; exit 1; }
