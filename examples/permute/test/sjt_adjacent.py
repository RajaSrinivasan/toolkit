#!/usr/bin/env python3
"""Check that consecutive SJT permutations differ by one adjacent swap."""
import sys

lines = sys.stdin.read().splitlines()
perms = []
for line in lines:
    if "permutation" in line:
        continue
    if len(line) < 15:
        print("short line:", repr(line), file=sys.stderr)
        sys.exit(1)
    perms.append(line[15:])
if len(perms) != 24:
    print("expected 24 permutations, got", len(perms), file=sys.stderr)
    sys.exit(1)
if perms[0] != "abcd":
    print("first is", perms[0], "not abcd", file=sys.stderr)
    sys.exit(1)
for a, b in zip(perms, perms[1:]):
    if len(a) != len(b):
        print("length mismatch", a, b, file=sys.stderr)
        sys.exit(1)
    diffs = [i for i in range(len(a)) if a[i] != b[i]]
    if (
        len(diffs) != 2
        or diffs[1] != diffs[0] + 1
        or a[diffs[0]] != b[diffs[1]]
        or a[diffs[1]] != b[diffs[0]]
    ):
        print("not an adjacent transposition:", a, "->", b, file=sys.stderr)
        sys.exit(1)
