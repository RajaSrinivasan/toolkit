#!/usr/bin/env bash
# Regression test for codemd listings.
# Non-Ada segment, line-range, and Execute output is golden and must stay
# byte-for-byte identical. Ada listings are golden for the Quarto fence.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"

CODEMD=${CODEMD:-$HERE/../../bin/codemd}
OUT=${OUT:-$HERE/out}
COMPARE=${COMPARE:-1}
GOLD=$HERE/golden

if [[ ! -x "$CODEMD" ]]; then
  echo "codemd binary not found or not executable: $CODEMD" >&2
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT/sh-star" "$OUT/gpr-star" "$OUT/ada-star"

fail=0

run() {
  local name=$1
  shift
  set +e
  "$CODEMD" "$@" > "$OUT/$name.stdout" 2> "$OUT/$name.stderr"
  local status=$?
  set -e
  printf '%s\n' "$status" > "$OUT/$name.exit"
  if [[ $status -ne 0 ]]; then
    echo "FAIL $name exited $status"
    fail=1
  fi
  if [[ -s "$OUT/$name.stderr" ]]; then
    echo "FAIL $name wrote stderr:"
    cat "$OUT/$name.stderr"
    fail=1
  fi
}

run sh-extract -x buildsh fixtures/sample.sh
run sh-lines -L 1-8 fixtures/sample.sh
run gpr-extract -x compiler fixtures/sample.gpr
run gpr-lines -L 2-5 fixtures/sample.gpr
run exec-echo -X "echo hello-from-codemd"
run exec-script -X "sh fixtures/emit.sh"
run exec-slice -L 2-1 -X "sh fixtures/emit.sh"
run sh-star -D"$OUT/sh-star" fixtures/sample.sh
run gpr-star -D"$OUT/gpr-star" fixtures/sample.gpr

run ada-demo -x demo fixtures/sample.adb
run ada-helper -x helper fixtures/sample.adb
run ada-lead -x lead fixtures/sample.adb
run ada-empty -x empty fixtures/sample.adb
run ada-lines -L 4-6 fixtures/sample.adb
run ada-lines-cap -c "Demo lines" -L 16-4 fixtures/sample.adb
run ads-api -x api fixtures/sample.ads
run ads-lines -L 1-5 fixtures/sample.ads
run ada-star -D"$OUT/ada-star" fixtures/sample.adb

if [[ "$COMPARE" != 1 ]]; then
  echo "captured codemd output in $OUT (compare skipped)"
  exit "$fail"
fi

if [[ ! -d "$GOLD" ]]; then
  echo "golden directory missing: $GOLD" >&2
  exit 1
fi

while IFS= read -r rel; do
  if [[ ! -f "$OUT/$rel" ]]; then
    echo "FAIL missing output $rel"
    fail=1
    continue
  fi
  if ! diff -u "$GOLD/$rel" "$OUT/$rel"; then
    echo "FAIL $rel differs from golden"
    fail=1
  fi
done < <(cd "$GOLD" && find . -type f | sed 's|^\./||' | sort)

if [[ $fail -ne 0 ]]; then
  echo "codemd listing tests failed"
  exit 1
fi

echo "codemd listing tests passed"
