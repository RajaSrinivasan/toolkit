#!/bin/bash
# Tests for the permute example. Safe to source from examples/test.sh.

BIN="${BIN:-../../bin/permute}"
fail=0
total=0

if [[ "${BASH_SOURCE[0]}" != "${0}" ]]; then
   _permute_done() { return "$1"; }
else
   _permute_done() { exit "$1"; }
fi

ok() {
   total=$((total + 1))
   printf "ok  %s\n" "$1"
}

bad() {
   total=$((total + 1))
   fail=$((fail + 1))
   printf "FAIL  %s\n" "$1"
   if [[ -n "${2:-}" ]]; then
      printf "%s\n" "$2"
   fi
}

# Permutation text: columns 16+ (6-wide count, 2 spaces, 5-char tag, 2 spaces).
perm_of() {
   # lines look like: "    1  FIRST  abc"
   printf "%s\n" "$1" | sed 's/^...............//'
}

totals_line() {
   printf "%s\n" "$1" | grep -E 'permutation'
}

count_of() {
   totals_line "$1" | awk '{print $1}'
}

algo_of() {
   totals_line "$1" | sed -n 's/.*algorithm=\([^ ]*\).*/\1/p'
}

first_perm() {
   printf "%s\n" "$1" | grep -E 'FIRST|BOTH' | head -n1 | sed 's/^...............//'
}

last_perm() {
   printf "%s\n" "$1" | grep -E 'LAST|BOTH' | tail -n1 | sed 's/^...............//'
}

perm_lines() {
   printf "%s\n" "$1" | grep -v 'permutation'
}

sorted_perms() {
   perm_lines "$1" | sed 's/^...............//' | sort
}

check_count_first_last() {
   local name="$1" out="$2" exp_count="$3" exp_first="$4" exp_last="$5" exp_algo="$6"
   local c f l a
   c=$(count_of "$out")
   f=$(first_perm "$out")
   l=$(last_perm "$out")
   a=$(algo_of "$out")
   if [[ "$c" == "$exp_count" && "$f" == "$exp_first" && "$l" == "$exp_last" && "$a" == "$exp_algo" ]]; then
      ok "$name"
   else
      bad "$name" "got count='$c' first='$f' last='$l' algo='$a' (expected $exp_count '$exp_first' '$exp_last' $exp_algo)
$out"
   fi
}

if [[ ! -x "$BIN" ]]; then
   echo "missing executable: $BIN" >&2
   _permute_done 1
fi

# --- lex (primary) ---

out=$("$BIN" abc) || { bad "lex abc exit"; out=""; }
check_count_first_last "lex abc" "$out" 6 "abc" "cba" "lex"

expect_abc=$'abc\nacb\nbac\nbca\ncab\ncba'
got_abc=$(perm_lines "$out" | sed 's/^...............//')
if [[ "$got_abc" == "$expect_abc" ]]; then
   ok "lex abc order"
else
   bad "lex abc order" "got:
$got_abc"
fi

out=$("$BIN" cba) || { bad "lex cba exit"; out=""; }
check_count_first_last "lex cba (sorts first)" "$out" 6 "abc" "cba" "lex"

# uniqueness precondition: repeated characters are refused
expect_rejected() {
   local name="$1"; shift
   local err st
   set +e
   err=$("$BIN" "$@" 2>&1)
   st=$?
   set -e
   if [[ $st -ne 0 ]] && printf "%s\n" "$err" | grep -qi "refused"; then
      ok "$name"
   else
      bad "$name" "status=$st err=$err"
   fi
}

expect_rejected "lex aab rejected" aab

out=$("$BIN" a) || { bad "lex a exit"; out=""; }
check_count_first_last "lex a" "$out" 1 "a" "a" "lex"
if printf "%s\n" "$out" | grep -q BOTH; then
   ok "lex a has BOTH tag"
else
   bad "lex a has BOTH tag" "$out"
fi

out=$("$BIN" "") || { bad "lex empty exit"; out=""; }
check_count_first_last "lex empty" "$out" 1 "" "" "lex"
if printf "%s\n" "$out" | grep -q BOTH; then
   ok "lex empty has BOTH tag"
else
   bad "lex empty has BOTH tag" "$out"
fi

expect_rejected "lex aaa rejected" aaa

# no args
set +e
err=$("$BIN" 2>&1)
st=$?
set -e
if [[ $st -ne 0 ]] && printf "%s\n" "$err" | grep -q "Usage:"; then
   ok "lex no args"
else
   bad "lex no args" "status=$st err=$err"
fi

# too long
set +e
err=$("$BIN" abcdefghijk 2>&1)
st=$?
set -e
if [[ $st -ne 0 ]] && printf "%s\n" "$err" | grep -qi "refused"; then
   ok "lex length 11 refused"
else
   bad "lex length 11 refused" "status=$st err=$err"
fi

# unknown algorithm
set +e
err=$("$BIN" -a foo abc 2>&1)
st=$?
set -e
if [[ $st -ne 0 ]]; then
   ok "unknown algorithm rejected"
else
   bad "unknown algorithm rejected" "$err"
fi

# --- heap ---

out=$("$BIN" -a heap abc) || { bad "heap abc exit"; out=""; }
check_count_first_last "heap abc" "$out" 6 "abc" "$(last_perm "$out")" "heap"
# first must be the input
if [[ "$(first_perm "$out")" == "abc" ]]; then
   ok "heap abc starts at input"
else
   bad "heap abc starts at input" "$out"
fi

expect_rejected "heap aab rejected" -a heap aab

out=$("$BIN" -a heap a) || { bad "heap a exit"; out=""; }
check_count_first_last "heap a" "$out" 1 "a" "a" "heap"

# --- sjt ---

out=$("$BIN" -a sjt abc) || { bad "sjt abc exit"; out=""; }
check_count_first_last "sjt abc" "$out" 6 "abc" "$(last_perm "$out")" "sjt"
if [[ "$(first_perm "$out")" == "abc" ]]; then
   ok "sjt abc starts at input"
else
   bad "sjt abc starts at input" "$out"
fi

expect_rejected "sjt aab rejected" -a sjt aab

out=$("$BIN" -a sjt a) || { bad "sjt a exit"; out=""; }
check_count_first_last "sjt a" "$out" 1 "a" "a" "sjt"

# --- set equality against lex for unique-char inputs ---

compare_set() {
   local algo="$1" input="$2"
   local lex_out algo_out
   lex_out=$("$BIN" -a lex "$input")
   algo_out=$("$BIN" -a "$algo" "$input")
   if [[ "$(sorted_perms "$lex_out")" == "$(sorted_perms "$algo_out")" ]]; then
      ok "$algo $input set equals lex"
   else
      bad "$algo $input set equals lex" "lex:
$(sorted_perms "$lex_out")

$algo:
$(sorted_perms "$algo_out")"
   fi
}

compare_set heap abc
compare_set sjt abc
compare_set heap abcd
compare_set sjt abcd
compare_set heap cba
compare_set sjt cba

# --- SJT adjacent-transposition property on abcd ---

sjt_out=$("$BIN" -a sjt abcd) || { bad "sjt abcd exit"; sjt_out=""; }
if printf "%s\n" "$sjt_out" | python3 "$(dirname "${BASH_SOURCE[0]}")/sjt_adjacent.py"
then
   ok "sjt abcd adjacent transpositions"
else
   bad "sjt abcd adjacent transpositions" "$sjt_out"
fi

# --- quiet mode ---

out=$("$BIN" -q abc) || { bad "quiet abc exit"; out=""; }
nlines=$(printf "%s\n" "$out" | grep -c . || true)
if [[ "$(count_of "$out")" == "6" && "$nlines" == "3" && "$(first_perm "$out")" == "abc" && "$(last_perm "$out")" == "cba" ]]; then
   ok "quiet lex abc prints first, last, totals"
else
   bad "quiet lex abc prints first, last, totals" "$out"
fi

# --- compare mode has all three algorithms ---

set +e
cmp_err=$({ "$BIN" -c abc 2>&1; } )
st=$?
set -e
if [[ $st -eq 0 ]] && printf "%s\n" "$cmp_err" | grep -q '^lex' \
   && printf "%s\n" "$cmp_err" | grep -q '^heap' \
   && printf "%s\n" "$cmp_err" | grep -q '^sjt'; then
   ok "compare mode table"
else
   bad "compare mode table" "status=$st $cmp_err"
fi

# lex count 6, heap/sjt count 6 for abc in the table
lex_c=$(printf "%s\n" "$cmp_err" | awk '/^lex/{print $2}')
heap_c=$(printf "%s\n" "$cmp_err" | awk '/^heap/{print $2}')
sjt_c=$(printf "%s\n" "$cmp_err" | awk '/^sjt/{print $2}')
if [[ "$lex_c" == "6" && "$heap_c" == "6" && "$sjt_c" == "6" ]]; then
   ok "compare mode counts for abc"
else
   bad "compare mode counts for abc" "$cmp_err"
fi

# --- library-level instantiations: ustring and vector ---

# default type is string and is recorded on the totals line
out=$("$BIN" abc) || true
if printf "%s\n" "$out" | grep -q 'type=string'; then
   ok "default type=string on totals"
else
   bad "default type=string on totals" "$out"
fi

set +e
err=$("$BIN" -t foo abc 2>&1)
st=$?
set -e
if [[ $st -ne 0 ]]; then
   ok "unknown type rejected"
else
   bad "unknown type rejected" "$err"
fi

for tname in ustring vector; do
   out=$("$BIN" -t "$tname" abc) || { bad "lex $tname abc exit"; out=""; }
   check_count_first_last "lex $tname abc" "$out" 6 "abc" "cba" "lex"
   if printf "%s\n" "$out" | grep -q "type=$tname"; then
      ok "lex $tname totals record type"
   else
      bad "lex $tname totals record type" "$out"
   fi

   out=$("$BIN" -t "$tname" -a heap abc) || { bad "heap $tname abc exit"; out=""; }
   c=$(count_of "$out")
   f=$(first_perm "$out")
   if [[ "$c" == "6" && "$f" == "abc" && "$(algo_of "$out")" == "heap" ]]; then
      ok "heap $tname abc"
   else
      bad "heap $tname abc" "$out"
   fi

   out=$("$BIN" -t "$tname" -a sjt abc) || { bad "sjt $tname abc exit"; out=""; }
   c=$(count_of "$out")
   f=$(first_perm "$out")
   if [[ "$c" == "6" && "$f" == "abc" && "$(algo_of "$out")" == "sjt" ]]; then
      ok "sjt $tname abc"
   else
      bad "sjt $tname abc" "$out"
   fi

   expect_rejected "lex $tname aab rejected" -t "$tname" aab
   expect_rejected "heap $tname aab rejected" -t "$tname" -a heap aab
   expect_rejected "sjt $tname aab rejected" -t "$tname" -a sjt aab

   out=$("$BIN" -t "$tname" a) || { bad "lex $tname a exit"; out=""; }
   check_count_first_last "lex $tname a" "$out" 1 "a" "a" "lex"

   out=$("$BIN" -t "$tname" "") || { bad "lex $tname empty exit"; out=""; }
   check_count_first_last "lex $tname empty" "$out" 1 "" "" "lex"

   # unique-char set equals the string instantiation
   lex_str=$("$BIN" abc)
   lex_t=$("$BIN" -t "$tname" abc)
   if [[ "$(sorted_perms "$lex_str")" == "$(sorted_perms "$lex_t")" ]]; then
      ok "lex $tname abc set equals string"
   else
      bad "lex $tname abc set equals string" "$lex_t"
   fi

   set +e
   cmp_err=$({ "$BIN" -t "$tname" -c abc 2>&1; })
   st=$?
   set -e
   lex_c=$(printf "%s\n" "$cmp_err" | awk '/^lex/{print $2}')
   heap_c=$(printf "%s\n" "$cmp_err" | awk '/^heap/{print $2}')
   sjt_c=$(printf "%s\n" "$cmp_err" | awk '/^sjt/{print $2}')
   if [[ $st -eq 0 && "$lex_c" == "6" && "$heap_c" == "6" && "$sjt_c" == "6" ]] \
      && printf "%s\n" "$cmp_err" | grep -q "type=$tname"; then
      ok "compare $tname abc"
   else
      bad "compare $tname abc" "status=$st $cmp_err"
   fi
done

# --- k-permutations and all-lengths mode ---

all_total() {
   printf "%s\n" "$1" | awk '/all lengths/{print $1; exit}'
}

# P(4,1..4) = 4, 12, 24, 24; sum = 64
out=$("$BIN" -k 1 abcd) || { bad "lex k=1 abcd exit"; out=""; }
check_count_first_last "lex k=1 abcd" "$out" 4 "a" "d" "lex"
if printf "%s\n" "$out" | grep -q 'k=1'; then
   ok "lex k=1 totals include k="
else
   bad "lex k=1 totals include k=" "$out"
fi

out=$("$BIN" -k 2 abcd) || { bad "lex k=2 abcd exit"; out=""; }
c=$(count_of "$out")
if [[ "$c" == "12" && "$(first_perm "$out")" == "ab" && "$(last_perm "$out")" == "dc" ]]; then
   ok "lex k=2 abcd P=12"
else
   bad "lex k=2 abcd P=12" "$out"
fi

out=$("$BIN" -k 3 abcd) || { bad "lex k=3 abcd exit"; out=""; }
if [[ "$(count_of "$out")" == "24" ]]; then
   ok "lex k=3 abcd P=24"
else
   bad "lex k=3 abcd P=24" "$out"
fi

out=$("$BIN" -k 4 abcd) || { bad "lex k=n abcd exit"; out=""; }
check_count_first_last "lex k=n abcd" "$out" 24 "abcd" "dcba" "lex"

# default k=n matches explicit -k 4
def=$("$BIN" abcd)
if [[ "$(sorted_perms "$def")" == "$(sorted_perms "$out")" ]]; then
   ok "lex default k=n equals -k 4 for abcd"
else
   bad "lex default k=n equals -k 4 for abcd"
fi

out=$("$BIN" -A abcd) || { bad "lex -A abcd exit"; out=""; }
if [[ "$(all_total "$out")" == "64" ]]; then
   ok "lex -A abcd total 64"
else
   bad "lex -A abcd total 64" "$out"
fi
# FIRST/LAST per k: four FIRST tags and four LAST (or BOTH) tags
nf=$(printf "%s\n" "$out" | grep -c FIRST || true)
nl=$(printf "%s\n" "$out" | grep -c LAST || true)
nb=$(printf "%s\n" "$out" | grep -c BOTH || true)
# k=1..4 each have FIRST and LAST (k=1 of 4 distinct chars is not BOTH)
if [[ "$nf" == "4" && "$nl" == "4" ]]; then
   ok "lex -A abcd FIRST/LAST tagged per k"
else
   bad "lex -A abcd FIRST/LAST tagged per k" "FIRST=$nf LAST=$nl BOTH=$nb
$out"
fi

# lex k=2 abc order
out=$("$BIN" -k 2 abc) || { bad "lex k=2 abc exit"; out=""; }
expect_k2=$'ab\nac\nba\nbc\nca\ncb'
got_k2=$(perm_lines "$out" | sed 's/^...............//')
if [[ "$got_k2" == "$expect_k2" ]]; then
   ok "lex k=2 abc order"
else
   bad "lex k=2 abc order" "got:
$got_k2"
fi

# -A abc total 15 = 3+6+6
out=$("$BIN" -A abc) || { bad "lex -A abc exit"; out=""; }
if [[ "$(all_total "$out")" == "15" ]]; then
   ok "lex -A abc total 15"
else
   bad "lex -A abc total 15" "$out"
fi

# invalid k
expect_rejected "k=0 rejected" -k 0 abc
expect_rejected "k>n rejected" -k 4 abc

# per algorithm and type: P(4,k) and -A total 64
for tname in string ustring vector; do
   typflag=()
   if [[ "$tname" != "string" ]]; then
      typflag=(-t "$tname")
   fi
   for algo in lex heap sjt; do
      aflag=()
      if [[ "$algo" != "lex" ]]; then
         aflag=(-a "$algo")
      fi
      for k in 1 2 3 4; do
         case $k in
            1) exp=4 ;;
            2) exp=12 ;;
            3) exp=24 ;;
            4) exp=24 ;;
         esac
         out=$("$BIN" "${typflag[@]}" "${aflag[@]}" -k "$k" abcd) || {
            bad "$algo $tname k=$k abcd exit"; out=""; }
         if [[ "$(count_of "$out")" == "$exp" ]]; then
            ok "$algo $tname k=$k abcd P=$exp"
         else
            bad "$algo $tname k=$k abcd P=$exp" "$out"
         fi
      done
      out=$("$BIN" "${typflag[@]}" "${aflag[@]}" -A abcd) || {
         bad "$algo $tname -A abcd exit"; out=""; }
      if [[ "$(all_total "$out")" == "64" ]]; then
         ok "$algo $tname -A abcd total 64"
      else
         bad "$algo $tname -A abcd total 64" "$out"
      fi
   done
done

# compare -A prints per-k counts and total 15 for abc
set +e
cmp_err=$({ "$BIN" -c -A abc 2>&1; })
st=$?
set -e
if [[ $st -eq 0 ]] && printf "%s\n" "$cmp_err" | grep -q 'total' \
   && printf "%s\n" "$cmp_err" | awk '/total/{print $2}' | grep -q 15 \
   && printf "%s\n" "$cmp_err" | awk '/^lex/{print $2}' | grep -q 15; then
   ok "compare -A abc counts"
else
   bad "compare -A abc counts" "status=$st $cmp_err"
fi

echo
if [[ $fail -eq 0 ]]; then
   echo "All $total permute tests passed."
else
   echo "$fail of $total permute tests failed."
fi
_permute_done $fail
