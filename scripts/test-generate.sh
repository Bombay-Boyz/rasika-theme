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
  (cd "$root" && cp -R tokens themes dtcg css assets docs examples "$tmp/t"/)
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
  if [ -n "$(find "$tmp/t" -name '.rasika-gen.*')" ]; then echo "FAIL  $name: a temporary file was left behind"; failures=$((failures + 1)); return; fi
  echo "ok    $name"
}

tpl=examples/website/index.template.html
# Portable in-place edits. BSD sed (macOS) has no `sed -i 'script' file` (it wants a backup suffix) and no GNU `0,/re/` address, so these
# use sed without -i and awk with plain-string matching, through a temporary file; likewise `stat` and `touch` differ.
crlf() { sed "s/\$/$(printf '\r')/" "$1" > "$1.new" && mv "$1.new" "$1"; }
cut_first() { awk -v m="$2" '!d && (i = index($0, m)) { $0 = substr($0, 1, i - 1) substr($0, i + length(m)); d = 1 } { print }' "$1" > "$1.new" && mv "$1.new" "$1"; }
swap_first() { awk -v m="$2" -v r="$3" '!d && (i = index($0, m)) { $0 = substr($0, 1, i - 1) r substr($0, i + length(m)); d = 1 } { print }' "$1" > "$1.new" && mv "$1.new" "$1"; }
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1"; }
fresh; printf '\377\376' >> "$tmp/t/$tpl";                               expect_write "write: invalid UTF-8 template is refused, nothing truncated" nz '^cannot read examples/website/index\.template\.html: '
fresh; crlf "$tmp/t/$tpl";                                               expect_write "write: CRLF template renders like an LF one" 0 ''
fresh; crlf "$tmp/t/$tpl";                                               expect "check: CRLF template matches the committed output" 0 ''
fresh; cut_first "$tmp/t/$tpl" '<!--@colours-->';                        expect_write "write: a missing marker is refused" nz 'marker missing from the template'
fresh; swap_first "$tmp/t/$tpl" '<!--@colours-->' '<!--@colors-->';      expect "check: a misspelt marker is refused" nz 'unknown marker'
fresh;                                                                   expect_write "write: a pristine tree regenerates identically" 0 '^generated$'


# --- obsolete generated files (an icon removed from the canon, say) -----------------------------------------------------
fresh; echo '<svg/>' > "$tmp/t/assets/icons/removed-from-canon.svg";            expect "check: an obsolete generated file is reported" nz '^generated files are out of date .*obsolete generated files .*assets/icons/removed-from-canon\.svg'
fresh; echo '<svg/>' > "$tmp/t/assets/icons/removed-from-canon.svg"; echo '# mine' > "$tmp/t/assets/icons/NOTES.md"
(cd "$tmp/t" && "$gen" >/dev/null 2>&1)
if [ -e "$tmp/t/assets/icons/removed-from-canon.svg" ]; then echo "FAIL  write: the obsolete generated file was not removed"; failures=$((failures + 1)); else echo "ok    write: the obsolete generated file is removed"; fi
if [ -e "$tmp/t/assets/icons/NOTES.md" ]; then echo "ok    write: a hand-written file with another suffix is left alone"; else echo "FAIL  write: a hand-written file was deleted"; failures=$((failures + 1)); fi

# --- permissions survive a rewrite ---------------------------------------------------------------------------------------
fresh; echo drift >> "$tmp/t/css/rasika.css"; chmod 640 "$tmp/t/css/rasika.css"
(cd "$tmp/t" && "$gen" >/dev/null 2>&1)
mode=$(stat -c %a "$tmp/t/css/rasika.css" 2>/dev/null || stat -f %Lp "$tmp/t/css/rasika.css")
[ "$mode" = 640 ] && echo "ok    write: a rewritten file keeps its permissions" || { echo "FAIL  write: mode became $mode, wanted 640"; failures=$((failures + 1)); }

# --- unchanged files are not rewritten ------------------------------------------------------------------------------------
fresh; touch -t 200101010000 "$tmp/t/css/rasika.css"
m0=$(mtime "$tmp/t/css/rasika.css")
(cd "$tmp/t" && "$gen" >/dev/null 2>&1)
[ "$(mtime "$tmp/t/css/rasika.css")" = "$m0" ] && echo "ok    write: an unchanged file keeps its modification time" || { echo "FAIL  write: an unchanged file was rewritten"; failures=$((failures + 1)); }

# --- concurrency: several generators at once against a damaged tree ---------------------------------------------------------
fresh; echo drift >> "$tmp/t/css/rasika.css"; echo drift >> "$tmp/t/tokens/color.json"; rm "$tmp/t/themes/dark.json"
pids=""
for i in 1 2 3 4 5 6 7 8; do (cd "$tmp/t" && "$gen" >"$tmp/out.$i" 2>&1) & pids="$pids $!"; done
bad=0; for p in $pids; do wait "$p" || bad=$((bad + 1)); done
if [ "$bad" -ne 0 ]; then echo "FAIL  concurrent: $bad of 8 generators failed: $(cat "$tmp"/out.* | head -3)"; failures=$((failures + 1)); else echo "ok    concurrent: 8 simultaneous generators all succeed"; fi
if ! diff -rq "$root/css" "$tmp/t/css" >/dev/null || ! diff -rq "$root/tokens" "$tmp/t/tokens" >/dev/null || ! diff -rq "$root/themes" "$tmp/t/themes" >/dev/null || ! diff -rq "$root/dtcg" "$tmp/t/dtcg" >/dev/null; then
  echo "FAIL  concurrent: the tree is not byte-identical to the pristine tree afterwards"; failures=$((failures + 1))
else echo "ok    concurrent: the tree is byte-identical to the pristine tree afterwards"; fi
if [ -n "$(find "$tmp/t" -name '.rasika-gen.*')" ]; then echo "FAIL  concurrent: a temporary file was left behind"; failures=$((failures + 1)); else echo "ok    concurrent: no temporary file was left behind"; fi

[ "$failures" -eq 0 ] && echo "all generator failure paths behave" || { echo "$failures failure(s)"; exit 1; }
