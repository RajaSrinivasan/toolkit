#!/usr/bin/env bash
# Tests for the cloner utility.
#
# Builds nothing: build utilities/cloner first (alr build), or set CLONER.
# The catalog used here is written next to a copy of the binary and points at
# this checkout, so no network is needed. Everything the tests produce goes
# under tests/out/: command stdout, stderr, and exit status, the generated
# projects, and the build logs of the template and of the generated projects.
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
CLONER=${CLONER:-$ROOT/utilities/bin/cloner}
OUT=${OUT:-$HERE/out}

if [[ ! -x "$CLONER" ]]; then
  echo "cloner binary not found or not executable: $CLONER" >&2
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT/bin" "$OUT/work"
cp "$CLONER" "$OUT/bin/cloner"
cat > "$OUT/bin/cloner.toml" <<CAT
[[templates]]
name = "cloner"
default = true
repo = "$ROOT"
path = "templates/cloner"

[[templates]]
name = "clitool"
repo = "$ROOT"
path = "templates/clitool"
CAT
C=$OUT/bin/cloner

pass=0
fail=0
ok()  { pass=$((pass + 1)); echo "PASS $1"; }
bad() { fail=$((fail + 1)); echo "FAIL $1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

# run NAME ARGS...: run cloner in $OUT/work, recording output.
run() {
  local name=$1; shift
  (cd "$OUT/work" && "$C" "$@") > "$OUT/$name.stdout" 2> "$OUT/$name.stderr"
  echo $? > "$OUT/$name.exit"
}
status() { cat "$OUT/$1.exit"; }

# list
run list list
check list-status '[[ $(status list) == 0 ]]'
check list-default 'grep -q "^cloner (default)" "$OUT/list.stdout"'
check list-clitool 'grep -q "^clitool " "$OUT/list.stdout"'

# the template builds as it stands
(cd "$ROOT/templates/cloner" && alr build) > "$OUT/template-build.log" 2>&1
check template-builds '[[ $? == 0 ]]'

# create with the default template; generated inside templates/ so the
# template's relative cmdtree pin still resolves
GEN=$ROOT/templates/cloner-test-gen
rm -rf "$GEN"
run create-default create gentool "$GEN"
check create-status '[[ $(status create-default) == 0 ]]'
check create-renamed-gpr '[[ -f $GEN/gentool.gpr ]]'
check create-renamed-sources '[[ -f $GEN/src/gentool.adb && -f $GEN/src/gentool_commands.ads && -f $GEN/src/gentool_commands.adb ]]'
check create-old-names-gone '[[ ! -e $GEN/cloner.gpr && ! -e $GEN/src/cloner.adb ]]'
check create-line-directive 'grep -q "^name = \"gentool\"" "$GEN/alire.toml"'
check create-insert 'grep -q "^--  generated for gentool from template cloner in " "$GEN/src/gentool.adb"'
check create-directives-stripped '! grep -rq -- "--\$\|#\$" "$GEN/src" "$GEN/alire.toml" "$GEN/gentool.gpr" "$GEN/Makefile"'
check create-alone-directive-removed '! grep -q -- "^--\$" "$GEN/src/gentool.adb"'
check create-stamp '[[ -f $GEN/.cloner.toml ]] && grep -q "^name = \"gentool\"" "$GEN/.cloner.toml"'
check create-no-build-dirs '[[ ! -e $GEN/obj && ! -e $GEN/bin && ! -e $GEN/alire && ! -e $GEN/config ]]'
(cd "$GEN" && alr build) > "$OUT/generated-build.log" 2>&1
check generated-builds '[[ $? == 0 ]]'
check generated-runs '[[ $($GEN/bin/gentool hello) == "hello from gentool" ]]'

# destination defaults to ./NAME, and an existing destination is refused
run create-existing create gentool "$GEN"
check create-existing-refused '[[ $(status create-existing) != 0 ]] && grep -q "already exists" "$OUT/create-existing.stderr"'

# DIRECTORY is the destination, TEMPLATE the third positional
run create-named-template create other "$OUT/work/other" clitool
check create-named-template-status '[[ $(status create-named-template) == 0 ]]'
check create-named-template-stamp 'grep -q "^template = \"clitool\"" "$OUT/work/other/.cloner.toml"'
run create-unknown-template create x "$OUT/work/x" nosuch
check create-unknown-template '[[ $(status create-unknown-template) != 0 ]] && grep -q "unknown template" "$OUT/create-unknown-template.stderr"'

# --macro and --keep-directives
run create-keep create kept "$OUT/work/kept" --keep-directives --macro year=1999
check keep-status '[[ $(status create-keep) == 0 ]]'
check keep-line-directive 'grep -q -- "procedure Kept is   --\$ line.replace" "$OUT/work/kept/src/kept.adb"'
check keep-file-directive 'grep -q -- "^--\$= rename" "$OUT/work/kept/kept.gpr"'
check keep-insert-directive 'grep -q -- "^--\$> print" "$OUT/work/kept/src/kept.adb" && grep -q -- "^--  generated for kept from template cloner in 1999" "$OUT/work/kept/src/kept.adb"'
check keep-alone-directive 'grep -qxF -- "--$" "$OUT/work/kept/src/kept.adb"'

# update
UPD=$ROOT/templates/cloner-test-upd
rm -rf "$UPD"
(cd "$OUT/work" && "$C" create upd "$UPD") > /dev/null 2>&1
echo "-- user edit" >> "$UPD/src/upd_commands.adb"
rm "$UPD/src/upd_commands.ads"
run update-new-files update "$UPD" --new-files
check update-new-files-adds '[[ -f $UPD/src/upd_commands.ads ]]'
check update-new-files-keeps-edit 'grep -q "user edit" "$UPD/src/upd_commands.adb"'
run update-replace update "$UPD" --replace
check update-replace-keeps-edit 'grep -q "kept edited file: src/upd_commands.adb" "$OUT/update-replace.stdout" && grep -q "user edit" "$UPD/src/upd_commands.adb"'
run update-force update "$UPD" --replace --force
check update-force-replaces '! grep -q "user edit" "$UPD/src/upd_commands.adb"'
run update-no-mode update "$UPD"
check update-needs-mode '[[ $(status update-no-mode) != 0 ]]'
mkdir -p "$OUT/work/nostamp"
run update-no-stamp update "$OUT/work/nostamp" --replace
check update-no-stamp '[[ $(status update-no-stamp) != 0 ]] && grep -q "not created by cloner" "$OUT/update-no-stamp.stderr"'
(cd "$UPD" && alr build) > "$OUT/updated-build.log" 2>&1
check updated-builds '[[ $? == 0 ]]'

# directive errors: fixture templates in a local git repo
FIX=$OUT/fixtures
mkdir -p "$FIX/bad-tag" "$FIX/py-error" "$FIX/none" "$FIX/markers/src"
printf 'x = 1   #$ line.replace("x", name)
y = 2   #$! boom
' > "$FIX/bad-tag/a.toml"
printf 'a = 1\nb = 2   #$ 1 / 0\n' > "$FIX/py-error/a.toml"
printf 'name = "t"   #$ None\n' > "$FIX/none/a.toml"
cat > "$FIX/markers/src/m.c" <<'C'
//$= rename("renamed.c")
int v = 0;   //$ line.replace("0", "1")
// plain // comment
C
printf -- '--$= rename("nope.ads")\npackage M is\nend M;\n' > "$FIX/markers/src/m.ads"
printf 'binary\0data cloner\n' > "$FIX/markers/blob.bin"
mkdir -p "$FIX/markers/docs"
printf 'cloner stays\n' > "$FIX/markers/docs/cloner.txt"
(cd "$FIX" && git init -q . && git add -A && git -c user.email=t@t -c user.name=t commit -qm fixtures)
cat >> "$OUT/bin/cloner.toml" <<CAT

[[templates]]
name = "bad-tag"
repo = "$FIX"
path = "bad-tag"

[[templates]]
name = "py-error"
repo = "$FIX"
path = "py-error"

[[templates]]
name = "none"
repo = "$FIX"
path = "none"

[[templates]]
name = "markers"
repo = "$FIX"
path = "markers"
CAT
run bad-tag create bt "$OUT/work/bt" bad-tag
check unknown-tag-error '[[ $(status bad-tag) != 0 ]] && grep -q "a.toml:2: unknown directive tag" "$OUT/bad-tag.stderr"'
check unknown-tag-rollback '[[ ! -e $OUT/work/bt ]]'
run py-error create pe "$OUT/work/pe" py-error
check python-error '[[ $(status py-error) != 0 ]] && grep -q "a.toml:2: Python error: ZeroDivisionError" "$OUT/py-error.stderr"'
run none create nn "$OUT/work/nn" none
check none-error '[[ $(status none) != 0 ]] && grep -q "returned nothing" "$OUT/none.stderr"'
run markers create mk "$OUT/work/mk" markers
check markers-status '[[ $(status markers) == 0 ]]'
check c-rename-and-line '[[ -f $OUT/work/mk/src/renamed.c ]] && grep -q "int v = 1;" "$OUT/work/mk/src/renamed.c"'
check ads-uses-dash-marker '[[ -f $OUT/work/mk/src/nope.ads ]]'
check binary-copied-unchanged 'cmp -s "$FIX/markers/blob.bin" "$OUT/work/mk/blob.bin"'
check directories-not-renamed '[[ -f $OUT/work/mk/docs/cloner.txt ]]'

# config errors
mv "$OUT/bin/cloner.toml" "$OUT/bin/cloner.toml.saved"
run no-config list
check missing-config '[[ $(status no-config) != 0 ]] && grep -q "not found" "$OUT/no-config.stderr"'
printf '[[templates]]\nname = "a"\nrepo = "x"\ndefault = true\n[[templates]]\nname = "b"\nrepo = "x"\ndefault = true\n' > "$OUT/bin/cloner.toml"
run two-defaults list
check two-defaults '[[ $(status two-defaults) != 0 ]] && grep -q "more than one" "$OUT/two-defaults.stderr"'
mv "$OUT/bin/cloner.toml.saved" "$OUT/bin/cloner.toml"

# help
run help --help
check help '[[ $(status help) == 0 ]] && grep -q "create" "$OUT/help.stdout"'

rm -rf "$GEN" "$UPD"
echo
echo "cloner tests: $pass passed, $fail failed; output in $OUT"
[[ $fail -eq 0 ]]
