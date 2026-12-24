#!/usr/bin/env bash
# Library tests for cmdtree.
#
# Builds nothing: build cmdtree/tests first (alr build), or set CMDTREE_TESTS
# to the test program. Every case runs the test program with one command
# line and records its stdout, stderr, and exit status under tests/out/,
# then compares all three with tests/golden/. Set UPDATE=1 to rewrite the
# golden files from the current output.
#
# The test program builds this tree:
#   demo [--verbose|-v] [--color C] [--version] [COMMAND]
#     hello [NAME] [--shout|-s] [--greeting|-g G]    0 or 1 argument
#     repeat TEXT [--times|-n N] [--macro|-m M]...   exactly 1 argument
#     count ARG ARG [ARG]                           2 or 3 arguments
#     fail                                          handler returns Failure
#     group                                         subcommands, no handler
#       leaf
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"

TESTS=${CMDTREE_TESTS:-$HERE/bin/cmdtree_tests}
OUT=${OUT:-$HERE/out}
GOLD=$HERE/golden
UPDATE=${UPDATE:-0}

if [[ ! -x "$TESTS" ]]; then
  echo "cmdtree test program not found or not executable: $TESTS" >&2
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT"
[[ "$UPDATE" == 1 ]] && mkdir -p "$GOLD"

pass=0
fail=0

# run NAME [ARGS...]
run() {
  local name=$1
  shift
  "$TESTS" "$@" > "$OUT/$name.stdout" 2> "$OUT/$name.stderr"
  printf '%s\n' "$?" > "$OUT/$name.exit"
  { printf '$ demo'; for a in "$@"; do printf ' %q' "$a"; done; printf '\n'; } \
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

# Help and version
run root-help --help
run root-help-short -h
run root-no-args
run sub-help hello --help
run sub-help-short repeat -h
run nested-help group leaf --help
run group-no-subcommand group
run version --version
run version-after-persistent -v --version

# --version only when Set_Version was called
CMDTREE_TEST_NO_VERSION=1 run version-not-set --version
CMDTREE_TEST_NO_VERSION=1 run version-not-set-help --help

# Persistent flag before and after the subcommand
run persistent-before -v hello Ada
run persistent-after hello --verbose Ada
run persistent-after-short hello -v Ada
run persistent-root --verbose

# Local flags
run local-short-and-long hello -s --greeting=Hi Bob
run local-value-separate hello -g Hi Bob
run local-value-attached hello -gHi Bob
run grouped-short-bools hello -sv Ada
run bool-equals-false hello --shout=false

# A local flag is rejected on a sibling command
run local-on-sibling hello --times 2
run local-on-sibling-other repeat --shout x
run local-root-on-child hello --color never

# A local flag of a subcommand may appear before its name
run local-before-subcommand --shout hello

# Repeatable string flag
run repeatable repeat --macro a=1 -m b=2 --times 3 x
run repeatable-none repeat x
run value-looks-like-flag repeat --macro --verbose x

# Integer flag
run integer-attached repeat x -n4
run integer-invalid repeat --times x y

# Positionals
run missing-positional repeat
run extra-positional repeat a b
run too-few-positionals count a
run too-many-positionals count a b c d
run positionals-ok count a b c
run dash-dash-ends-flags hello -- --shout

# Errors
run unknown-command frobnicate
run unknown-flag hello --unknown
run unknown-short-flag hello -z
run missing-flag-value --color

# Handlers see parsed flags and positionals, and can report failure
run handler-root
run handler-sees-values hello -s --greeting Yo Ada
run handler-failure fail

echo
echo "cmdtree tests: $pass passed, $fail failed; output in $OUT"
[[ $fail -eq 0 ]]
