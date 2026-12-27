#!/usr/bin/env bash
# Offline tests of the books example, checked against golden output.
#
# Builds nothing: build examples/books first (alr build), or set BOOKS.
# A local Python server (tests/server.py) stands in for Open Library, the
# covers API, Gutenberg, and the Internet Archive, so no network is used.
# Every run records stdout, stderr, and exit status under tests/out/, plus
# the saved search files, downloaded files, and the server request log.
# stdout, stderr, and exit status are compared with tests/golden/.
# UPDATE=1 rewrites the golden files.
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"

BOOKS=${BOOKS:-$HERE/../../bin/books}
OUT=${OUT:-$HERE/out}
GOLD=$HERE/golden
FIX=$HERE/fixtures
UPDATE=${UPDATE:-0}

if [[ ! -x "$BOOKS" ]]; then
  echo "books binary not found or not executable: $BOOKS" >&2
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT"
[[ "$UPDATE" == 1 ]] && mkdir -p "$GOLD"

LOG=$OUT/server-requests.log
: > "$LOG"
python3 "$HERE/server.py" "$FIX" "$LOG" "$OUT/server-port" &
SERVER=$!
trap 'kill $SERVER 2>/dev/null' EXIT
for _ in $(seq 1 50); do
  [[ -s "$OUT/server-port" ]] && break
  sleep 0.1
done
PORT=$(cat "$OUT/server-port")
BASE="http://127.0.0.1:$PORT"
export BOOKS_OPENLIBRARY_URL=$BASE
export BOOKS_COVERS_URL=$BASE
export BOOKS_GUTENBERG_URL=$BASE
export BOOKS_ARCHIVE_URL=$BASE

pass=0
fail=0

# check NAME: compare OUT/NAME.{stdout,stderr,exit} with the golden files.
check() {
  local name=$1
  if [[ "$UPDATE" == 1 ]]; then
    for ext in stdout stderr exit; do
      cp "$OUT/$name.$ext" "$GOLD/$name.$ext"
    done
    echo "updated $name"
    return
  fi
  local ok=1
  for ext in stdout stderr exit; do
    if [[ ! -f "$GOLD/$name.$ext" ]]; then
      echo "FAIL $name: missing golden $name.$ext"
      ok=0
    elif ! cmp -s "$GOLD/$name.$ext" "$OUT/$name.$ext"; then
      echo "FAIL $name: $ext differs"
      diff -u "$GOLD/$name.$ext" "$OUT/$name.$ext" | sed 's/^/    /'
      ok=0
    fi
  done
  if [[ $ok == 1 ]]; then
    pass=$((pass + 1))
    echo "PASS $name (exit $(cat "$OUT/$name.exit"))"
  else
    fail=$((fail + 1))
  fi
}

# run NAME ARGS...: run books in the case directory OUT/NAME.d.
run() {
  local name=$1
  shift
  local dir=$OUT/$name.d
  mkdir -p "$dir"
  (cd "$dir" && "$BOOKS" "$@") > "$OUT/$name.stdout" 2> "$OUT/$name.stderr"
  printf '%s\n' "$?" > "$OUT/$name.exit"
  { printf '$ books'; for a in "$@"; do printf ' %q' "$a"; done; printf '\n'; } \
    > "$OUT/$name.cmd"
  check "$name"
}

# expect NAME CONDITION...: an extra assertion beyond the golden files.
expect() {
  local name=$1
  shift
  if "$@"; then
    pass=$((pass + 1))
    echo "PASS $name"
  else
    fail=$((fail + 1))
    echo "FAIL $name"
  fi
}

requests_since() {  # requests_since LINE_COUNT PATTERN
  tail -n +"$(($1 + 1))" "$LOG" | grep -c -- "$2"
}
log_lines() { wc -l < "$LOG" | tr -d ' '; }

run help --help
run search-help search --help
run download-help download --help
run search-no-terms search
run search-limit-zero search --author austen --limit 0

# search saves the default file, books-search.json, in the current directory.
run search-default search --author austen --title "pride and prejudice" --limit 3
expect search-default-file test -f "$OUT/search-default.d/books-search.json"
expect search-default-keeps-raw-response \
  grep -qF "$(cat "$FIX/search-response.json")" "$OUT/search-default.d/books-search.json"
expect search-default-records-query \
  grep -qF '"author": "austen"' "$OUT/search-default.d/books-search.json"

# --save-json chooses another name.
run search-save-json search --title "pride and prejudice" --limit 3 --save-json austen.json
expect search-save-json-file test -f "$OUT/search-save-json.d/austen.json"
expect search-save-json-no-default test ! -e "$OUT/search-save-json.d/books-search.json"

# download with no saved search: non-zero, says to run books search first.
run download-no-saved download

# download --from FILE reads the named fixture.
mkdir -p "$OUT/download-from.d"
cp "$FIX/saved-search.json" "$OUT/download-from.d/named.json"
before=$(log_lines)
run download-from download --from named.json --pick 1
expect download-from-cover cmp -s "$FIX/cover.jpg" "$OUT/download-from.d/downloads/1-pride-and-prejudice-cover.jpg"
expect download-from-gutenberg-text cmp -s "$FIX/gutenberg.txt" "$OUT/download-from.d/downloads/1-pride-and-prejudice.txt"
expect download-from-no-search test "$(requests_since "$before" /search.json)" = 0

# Internet Archive fallback when the result has no Gutenberg id.
mkdir -p "$OUT/download-ia.d"
cp "$FIX/saved-search.json" "$OUT/download-ia.d/books-search.json"
before=$(log_lines)
run download-ia download --pick 2 --text
expect download-ia-text cmp -s "$FIX/archive.txt" "$OUT/download-ia.d/downloads/2-pride-prejudice-an-ia-only-scan.txt"
expect download-ia-no-search test "$(requests_since "$before" /search.json)" = 0

# A result with no cover and no text.
mkdir -p "$OUT/download-none.d"
cp "$FIX/saved-search.json" "$OUT/download-none.d/books-search.json"
run download-none download --pick 3

# Existing files are kept unless --force.
mkdir -p "$OUT/download-no-overwrite.d/downloads"
cp "$FIX/saved-search.json" "$OUT/download-no-overwrite.d/books-search.json"
echo "keep me" > "$OUT/download-no-overwrite.d/downloads/1-pride-and-prejudice.txt"
run download-no-overwrite download --pick 1
expect download-no-overwrite-kept grep -qx "keep me" "$OUT/download-no-overwrite.d/downloads/1-pride-and-prejudice.txt"
mkdir -p "$OUT/download-force.d/downloads"
cp "$FIX/saved-search.json" "$OUT/download-force.d/books-search.json"
echo "keep me" > "$OUT/download-force.d/downloads/1-pride-and-prejudice.txt"
run download-force download --pick 1 --force --out downloads
expect download-force-replaced cmp -s "$FIX/gutenberg.txt" "$OUT/download-force.d/downloads/1-pride-and-prejudice.txt"

# --pick out of range, missing --from file, invalid and foreign JSON.
mkdir -p "$OUT/download-pick-range.d" "$OUT/download-pick-zero.d" "$OUT/download-from-missing.d" \
  "$OUT/download-invalid.d" "$OUT/download-not-saved.d" "$OUT/download-empty.d"
cp "$FIX/saved-search.json" "$OUT/download-pick-range.d/books-search.json"
cp "$FIX/saved-search.json" "$OUT/download-pick-zero.d/books-search.json"
cp "$FIX/invalid.json" "$OUT/download-invalid.d/books-search.json"
cp "$FIX/not-saved.json" "$OUT/download-not-saved.d/books-search.json"
cp "$FIX/saved-empty.json" "$OUT/download-empty.d/books-search.json"
before=$(log_lines)
run download-pick-range download --pick 4
run download-pick-zero download --pick 0
run download-from-missing download --from nope.json
run download-invalid download
run download-not-saved download
run download-empty download
run download-author-flag download --author austen
after_search=$(requests_since "$before" /search.json)
expect download-errors-no-search test "$after_search" = 0
expect download-errors-no-requests test "$(requests_since "$before" GET)" = 0

echo
echo "books example tests: $pass passed, $fail failed; output in $OUT"
[[ $fail -eq 0 ]]
