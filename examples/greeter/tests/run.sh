#!/usr/bin/env bash
# Sample runs of the greeter example, checked against golden output.
#
# Builds nothing: build examples/greeter first (alr build), or set GREETER.
# Every run records stdout, stderr, and exit status under tests/out/, and
# compares all three with tests/golden/. UPDATE=1 rewrites the golden files.
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"

GREETER=${GREETER:-$HERE/../../bin/greeter}
OUT=${OUT:-$HERE/out}
GOLD=$HERE/golden
UPDATE=${UPDATE:-0}

if [[ ! -x "$GREETER" ]]; then
  echo "greeter binary not found or not executable: $GREETER" >&2
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT"
[[ "$UPDATE" == 1 ]] && mkdir -p "$GOLD"

pass=0
fail=0

run() {
  local name=$1
  shift
  "$GREETER" "$@" > "$OUT/$name.stdout" 2> "$OUT/$name.stderr"
  printf '%s\n' "$?" > "$OUT/$name.exit"
  { printf '$ greeter'; for a in "$@"; do printf ' %q' "$a"; done; printf '\n'; } \
    > "$OUT/$name.cmd"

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
    elif ! cmp -s "$OUT/$name.$ext" "$GOLD/$name.$ext"; then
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

run help --help
run help-short -h
run version --version
run no-args
run hello hello
run hello-names hello Ada Grace
run hello-shout hello -s Ada
run hello-verbose-before -v hello --greeting Hi Ada
run hello-verbose-after hello --greeting=Hi -v Bob
run hello-help hello --help
run repeat-help repeat -h
run repeat repeat hi --times 3 --number
run repeat-default repeat hi
run repeat-negative repeat hi -n -1
run repeat-missing repeat
run repeat-extra repeat a b
run local-on-sibling hello --times 2
run unknown-command bogus

echo
echo "greeter example tests: $pass passed, $fail failed; output in $OUT"
[[ $fail -eq 0 ]]
