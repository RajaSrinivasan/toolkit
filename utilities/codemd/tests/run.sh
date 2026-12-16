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
run ada-messy -x messy fixtures/messy.adb
run ads-messy -x spec fixtures/messy.ads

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

# --gnatformat / -g is opt-in. These checks are not golden files: they compare
# the flag against an independent gnatformat run, and they check that non-Ada
# sources and Execute stay byte-identical. Goldens above were produced with
# the flag off.
fmt_dir=$OUT/gnatformat
mkdir -p "$fmt_dir"

normalize() {
  sed -e 's/^Processing file .*/Processing file INPUT/' \
      -e 's|^\*\*Caption: .*Reference : .*|\*\*Caption: CAPTION Reference : INPUT\*\*|' \
      -e 's|^\*\*Reference : .*|\*\*Reference : INPUT\*\*|' "$1"
}

same() {
  local name=$1
  local left=$2
  local right=$3
  if ! diff -u "$left" "$right"; then
    echo "FAIL $name"
    fail=1
  fi
}

# Failure must not print a listing. stdout stays empty; the reason is on stderr.
expect_fail() {
  local name=$1
  shift
  set +e
  "$@" > "$fmt_dir/$name.stdout" 2> "$fmt_dir/$name.stderr"
  local status=$?
  set -e
  printf '%s\n' "$status" > "$fmt_dir/$name.exit"
  if [[ $status -eq 0 ]]; then
    echo "FAIL $name exited 0"
    fail=1
  fi
  if [[ -s "$fmt_dir/$name.stdout" ]]; then
    echo "FAIL $name wrote a listing to stdout"
    cat "$fmt_dir/$name.stdout"
    fail=1
  fi
  if ! grep -q "gnatformat" "$fmt_dir/$name.stderr"; then
    echo "FAIL $name stderr does not mention gnatformat"
    cat "$fmt_dir/$name.stderr"
    fail=1
  fi
}

if ! command -v gnatformat >/dev/null 2>&1; then
  echo "FAIL gnatformat is not on PATH; run utilities/install-gnatformat.sh" >&2
  fail=1
else
  work=$fmt_dir/work
  pre=$fmt_dir/pre
  tmp=$fmt_dir/tmp
  rm -rf "$work" "$pre" "$tmp"
  mkdir -p "$work" "$pre" "$tmp"

  cp fixtures/messy.adb "$work/messy.adb"
  cp fixtures/messy.ads "$work/messy.ads"
  cp "$work/messy.adb" "$work/messy.adb.before"
  cp "$work/messy.ads" "$work/messy.ads.before"
  cp fixtures/sample.adb "$work/sample.adb.before"
  cp fixtures/sample.ads "$work/sample.ads.before"
  cp fixtures/sample.sh "$work/sample.sh.before"
  cp fixtures/sample.gpr "$work/sample.gpr.before"

  # Already-formatted Ada: the flag must not change the listing.
  "$CODEMD" -x api fixtures/sample.ads > "$fmt_dir/ads-off.stdout"
  "$CODEMD" --gnatformat -x api fixtures/sample.ads > "$fmt_dir/ads-on.stdout"
  "$CODEMD" -g -x api fixtures/sample.ads > "$fmt_dir/ads-short.stdout"
  same "sample.ads --gnatformat matches flag off" \
    "$fmt_dir/ads-off.stdout" "$fmt_dir/ads-on.stdout"
  same "sample.ads -g matches --gnatformat" \
    "$fmt_dir/ads-on.stdout" "$fmt_dir/ads-short.stdout"
  same "sample.ads --gnatformat matches golden" \
    "$GOLD/ads-api.stdout" "$fmt_dir/ads-on.stdout"

  format_and_compare() {
    local label=$1
    local src_name=$2
    local segment=$3
    cp "fixtures/$src_name" "$pre/$src_name"
    gnatformat --no-project "$pre/$src_name"

    TMPDIR=$tmp "$CODEMD" --gnatformat -x "$segment" "$work/$src_name" \
      > "$fmt_dir/${label}-on.stdout" 2> "$fmt_dir/${label}-on.stderr"
    if [[ -s "$fmt_dir/${label}-on.stderr" ]]; then
      echo "FAIL ${label} --gnatformat wrote stderr"
      cat "$fmt_dir/${label}-on.stderr"
      fail=1
    fi
    "$CODEMD" -x "$segment" "$pre/$src_name" > "$fmt_dir/${label}-pre.stdout"
    normalize "$fmt_dir/${label}-on.stdout" > "$fmt_dir/${label}-on.norm"
    normalize "$fmt_dir/${label}-pre.stdout" > "$fmt_dir/${label}-pre.norm"
    same "${label} --gnatformat matches a preformatted copy" \
      "$fmt_dir/${label}-pre.norm" "$fmt_dir/${label}-on.norm"

    if cmp -s "$fmt_dir/${label}-on.stdout" "$OUT/${label}.stdout" 2>/dev/null; then
      # ada-messy / ads-messy goldens are the unformatted listings.
      if [[ "$label" == "ada-messy" || "$label" == "ads-messy" ]]; then
        echo "FAIL ${label} --gnatformat did not change the listing"
        fail=1
      fi
    fi

    if grep -q "codemd-gnatformat" "$fmt_dir/${label}-on.stdout"; then
      echo "FAIL ${label} leaked the temporary path"
      fail=1
    fi
    if ! grep -q "Processing file $work/$src_name" "$fmt_dir/${label}-on.stdout"; then
      echo "FAIL ${label} did not report the original path"
      fail=1
    fi

    # -g is the same switch.
    TMPDIR=$tmp "$CODEMD" -g -x "$segment" "$work/$src_name" \
      > "$fmt_dir/${label}-short.stdout" 2> "$fmt_dir/${label}-short.stderr"
    same "${label} -g matches --gnatformat" \
      "$fmt_dir/${label}-on.stdout" "$fmt_dir/${label}-short.stdout"

    # Line-range overload reads the formatted copy and still cites the original.
    TMPDIR=$tmp "$CODEMD" --gnatformat -L 1-4 "$work/$src_name" \
      > "$fmt_dir/${label}-lines-on.stdout"
    "$CODEMD" -L 1-4 "$pre/$src_name" > "$fmt_dir/${label}-lines-pre.stdout"
    normalize "$fmt_dir/${label}-lines-on.stdout" > "$fmt_dir/${label}-lines-on.norm"
    normalize "$fmt_dir/${label}-lines-pre.stdout" > "$fmt_dir/${label}-lines-pre.norm"
    same "${label} line range matches a preformatted copy" \
      "$fmt_dir/${label}-lines-pre.norm" "$fmt_dir/${label}-lines-on.norm"
    if ! grep -q "Reference : $work/$src_name" "$fmt_dir/${label}-lines-on.stdout"; then
      echo "FAIL ${label} line range did not cite the original file"
      fail=1
    fi

    mkdir -p "$fmt_dir/${label}-star-on" "$fmt_dir/${label}-star-pre"
    TMPDIR=$tmp "$CODEMD" --gnatformat -D"$fmt_dir/${label}-star-on" "$work/$src_name" \
      > "$fmt_dir/${label}-star-on.stdout"
    "$CODEMD" -D"$fmt_dir/${label}-star-pre" "$pre/$src_name" \
      > "$fmt_dir/${label}-star-pre.stdout"
    same "${label} star segment file" \
      "$fmt_dir/${label}-star-pre/${segment}.md" \
      "$fmt_dir/${label}-star-on/${segment}.md"
  }

  format_and_compare ada-messy messy.adb messy
  format_and_compare ads-messy messy.ads spec

  if ! cmp -s "$work/messy.adb.before" "$work/messy.adb"; then
    echo "FAIL --gnatformat modified messy.adb"
    fail=1
  fi
  if ! cmp -s "$work/messy.ads.before" "$work/messy.ads"; then
    echo "FAIL --gnatformat modified messy.ads"
    fail=1
  fi
  if find "$tmp" -mindepth 1 -print | grep -q .; then
    echo "FAIL temporary files were left behind"
    find "$tmp" -mindepth 1 -print
    fail=1
  fi

  # Non-Ada languages stay byte-identical with the flag on.
  "$CODEMD" -x buildsh fixtures/sample.sh > "$fmt_dir/sh-off.stdout"
  "$CODEMD" --gnatformat -x buildsh fixtures/sample.sh > "$fmt_dir/sh-on.stdout"
  "$CODEMD" -g -L 1-8 fixtures/sample.sh > "$fmt_dir/sh-lines-on.stdout"
  "$CODEMD" -L 1-8 fixtures/sample.sh > "$fmt_dir/sh-lines-off.stdout"
  "$CODEMD" -x compiler fixtures/sample.gpr > "$fmt_dir/gpr-off.stdout"
  "$CODEMD" --gnatformat -x compiler fixtures/sample.gpr > "$fmt_dir/gpr-on.stdout"
  same "shell --gnatformat" "$fmt_dir/sh-off.stdout" "$fmt_dir/sh-on.stdout"
  same "shell -g line range" "$fmt_dir/sh-lines-off.stdout" "$fmt_dir/sh-lines-on.stdout"
  same "gpr --gnatformat" "$fmt_dir/gpr-off.stdout" "$fmt_dir/gpr-on.stdout"
  same "shell --gnatformat matches golden" "$GOLD/sh-extract.stdout" "$fmt_dir/sh-on.stdout"
  same "gpr --gnatformat matches golden" "$GOLD/gpr-extract.stdout" "$fmt_dir/gpr-on.stdout"

  # Execute ignores the flag.
  "$CODEMD" -X "echo hello-from-codemd" > "$fmt_dir/exec-off.stdout"
  "$CODEMD" --gnatformat -X "echo hello-from-codemd" > "$fmt_dir/exec-on.stdout"
  "$CODEMD" -L 2-1 -X "sh fixtures/emit.sh" > "$fmt_dir/exec-slice-off.stdout"
  "$CODEMD" -g -L 2-1 -X "sh fixtures/emit.sh" > "$fmt_dir/exec-slice-on.stdout"
  same "execute --gnatformat" "$fmt_dir/exec-off.stdout" "$fmt_dir/exec-on.stdout"
  same "execute -g slice" "$fmt_dir/exec-slice-off.stdout" "$fmt_dir/exec-slice-on.stdout"
  same "execute --gnatformat matches golden" "$GOLD/exec-echo.stdout" "$fmt_dir/exec-on.stdout"

  # Invalid Ada: gnatformat fails, the source is untouched, nothing is listed.
  printf '%s\n' '-- codemd: begin segment=bad caption="bad"' 'this is not ada' '-- codemd: end' \
    > "$work/bad.adb"
  cp "$work/bad.adb" "$work/bad.adb.before"
  TMPDIR=$tmp "$CODEMD" --gnatformat -x bad "$work/bad.adb" \
    > "$fmt_dir/bad.stdout" 2> "$fmt_dir/bad.stderr" || bad_status=$?
  bad_status=${bad_status:-0}
  if [[ "$bad_status" -eq 0 ]]; then
    echo "FAIL invalid Ada --gnatformat exited 0"
    fail=1
  fi
  if [[ -s "$fmt_dir/bad.stdout" ]]; then
    echo "FAIL invalid Ada --gnatformat wrote a listing"
    fail=1
  fi
  if ! grep -q "gnatformat failed" "$fmt_dir/bad.stderr"; then
    echo "FAIL invalid Ada stderr does not explain the failure"
    cat "$fmt_dir/bad.stderr"
    fail=1
  fi
  if ! cmp -s "$work/bad.adb.before" "$work/bad.adb"; then
    echo "FAIL invalid Ada source was modified"
    fail=1
  fi

  if ! cmp -s fixtures/sample.adb "$work/sample.adb.before"; then
    echo "FAIL sample.adb fixture changed"
    fail=1
  fi
  if ! cmp -s fixtures/sample.ads "$work/sample.ads.before"; then
    echo "FAIL sample.ads fixture changed"
    fail=1
  fi
  if ! cmp -s fixtures/sample.sh "$work/sample.sh.before"; then
    echo "FAIL sample.sh fixture changed"
    fail=1
  fi
  if ! cmp -s fixtures/sample.gpr "$work/sample.gpr.before"; then
    echo "FAIL sample.gpr fixture changed"
    fail=1
  fi
fi

# The option was requested and the tool is absent: fail clearly, and do not
# touch the source. Non-Ada and Execute still run with the flag and no tool.
missing_tmp=$fmt_dir/tmp-missing
rm -rf "$missing_tmp"
mkdir -p "$missing_tmp" "$fmt_dir/missing"
cp fixtures/messy.adb "$fmt_dir/missing/messy.adb"
cp "$fmt_dir/missing/messy.adb" "$fmt_dir/missing/messy.adb.before"
expect_fail missing-ada \
  env PATH="/usr/bin:/bin" TMPDIR="$missing_tmp" \
  "$CODEMD" --gnatformat -x messy "$fmt_dir/missing/messy.adb"
if ! grep -q "not on PATH" "$fmt_dir/missing-ada.stderr"; then
  echo "FAIL missing gnatformat message is not explicit"
  cat "$fmt_dir/missing-ada.stderr"
  fail=1
fi
if ! cmp -s "$fmt_dir/missing/messy.adb.before" "$fmt_dir/missing/messy.adb"; then
  echo "FAIL missing gnatformat modified the Ada source"
  fail=1
fi
if find "$missing_tmp" -mindepth 1 -print | grep -q .; then
  echo "FAIL missing gnatformat left temporary files"
  find "$missing_tmp" -mindepth 1 -print
  fail=1
fi

env PATH="/usr/bin:/bin" "$CODEMD" --gnatformat -x buildsh fixtures/sample.sh \
  > "$fmt_dir/missing-sh.stdout" 2> "$fmt_dir/missing-sh.stderr"
same "non-Ada without gnatformat on PATH matches golden" \
  "$GOLD/sh-extract.stdout" "$fmt_dir/missing-sh.stdout"
if [[ -s "$fmt_dir/missing-sh.stderr" ]]; then
  echo "FAIL non-Ada without gnatformat wrote stderr"
  cat "$fmt_dir/missing-sh.stderr"
  fail=1
fi

env PATH="/usr/bin:/bin" "$CODEMD" -g -X "echo hello-from-codemd" \
  > "$fmt_dir/missing-exec.stdout" 2> "$fmt_dir/missing-exec.stderr"
same "Execute without gnatformat on PATH matches golden" \
  "$GOLD/exec-echo.stdout" "$fmt_dir/missing-exec.stdout"
if [[ -s "$fmt_dir/missing-exec.stderr" ]]; then
  echo "FAIL Execute without gnatformat wrote stderr"
  cat "$fmt_dir/missing-exec.stderr"
  fail=1
fi

help_out=$fmt_dir/help.txt
"$CODEMD" --help > "$help_out" 2> "$fmt_dir/help.stderr" || true
if ! grep -q -- "--gnatformat" "$help_out" "$fmt_dir/help.stderr"; then
  echo "FAIL --help does not document --gnatformat"
  fail=1
fi

if [[ $fail -ne 0 ]]; then
  echo "codemd gnatformat tests failed"
  exit 1
fi

echo "codemd gnatformat tests passed"
