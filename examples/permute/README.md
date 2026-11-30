# permute

Generate k-permutations of a short sequence of unique elements.  The
generic package `Permutations` walks an indexable, mutable sequence and
calls a `Visit` callback for each k-length arrangement.  Lexicographic
order of the arrangements is the default.  Iterative Heap and
Steinhaus–Johnson–Trotter enumerate k-subsets of positions, then permute
each subset.  Elements must be unique.

## Build and run

From this directory:

```
alr build
../bin/permute [-a lex|heap|sjt] [-t string|ustring|vector] [-k K] [-A] [-q] [-c] <string>
```

- `-a` / `--algorithm`  `lex` (default), `heap`, or `sjt`
- `-t` / `--type`       which library-level instantiation to use
  (`string` default, `ustring`, or `vector`)
- `-k` / `--k`          arrangement length K (default: n, the full sequence)
- `-A` / `--all-lengths` generate every length k = 1 .. n
- `-q` / `--quiet`      print only the FIRST/LAST (or BOTH) lines and the totals
- `-c` / `--compare`    run all three algorithms; print P(n,k) counts, swaps, elapsed

Length 8–10 warns on stderr; length greater than 10 is refused
(`10!` is 3,628,800).  An empty argument with the default k = n is treated
as `0! = 1`.  Explicit `-k 0`, or k greater than n, is refused.
Input with a repeated character is refused (each element must be unique).

## Definition

A **k-permutation** of a sequence of n unique elements is an arrangement
of k of those elements (order matters, no repetition).  The number of
k-permutations is

```
P(n, k) = n! / (n-k)!     for 0 <= k <= n,  with P(n, 0) = 1
```

This program generates k in 1 .. n (`Arrangements` in the generic is
`P(n, k)`).  The default is k = n, the familiar n! permutations of the
full sequence.  `-k K` selects one length.  `-A` generates every length
from 1 to n.  The all-lengths total is

```
sum_{k=1}^{n} P(n, k)
```

For n = 3 (sequence `abc`):

| k | P(3, k) | lex arrangements |
|---|---------|------------------|
| 1 | 3       | a, b, c |
| 2 | 6       | ab, ac, ba, bc, ca, cb |
| 3 | 6       | abc, acb, bac, bca, cab, cba |
| all | 15    | |

In all-lengths mode, FIRST and LAST (and the per-line count) apply to
each k separately: they mark the first and last k-permutation of that
length, not the first and last of the entire run.  A `k=…` totals line
is printed at the end of each length, then a grand `all lengths` total.

Lexicographic mode emits k-permutations in lexicographic order of the
arrangements themselves.  Heap and SJT enumerate the k-subsets of
*positions* in lexicographic order, then emit every permutation of each
subset.  Those two orders generally differ from lex order when k < n.
For `abc` and k = 2, Heap/SJT emit `ab, ba, ac, ca, bc, cb`.

## Instantiations


The generic is not instantiated inside the main program.  Each
instantiation is a clearly named library unit:

| Unit | Sequence | Element |
|---|---|---|
| `String_Permutations` | `String` | `Character` |
| `Unbounded_String_Permutations` | `Ada.Strings.Unbounded.Unbounded_String` | `Character` |
| `Character_Vector_Permutations` | `Character_Vectors.Vector` (a bounded vector of `Character`) | `Character` |

Accessors that the generic needs (`Length`, `First`, `Element`,
`Replace_Element`) live in the matching `*_Ops` packages.

## Type restrictions

`Permutations` does **not** accept an arbitrary iterable container.

It requires:

- **Random access by a discrete index.**  Occupied indices must be the
  contiguous range `First .. First + Length - 1` (when `Length > 0`).
- **In-place mutation** via `Replace_Element`.  Generation only
  rearranges existing elements; it never changes the length.
- **An element ordering `"<"`** that is a strict weak order.  This is a
  package formal, so it has to be supplied even if you only call Heap or
  SJT.  It is used by the lexicographic generator to sort and step, and
  to decide uniqueness (two elements are equal when neither `A < B` nor
  `B < A`).  There is no formal `"="`.
- **Unique elements.**  This is a precondition of `Generate`,
  `Generate_Heap`, and `Generate_SJT`.  If two positions hold equivalent
  elements, those procedures raise `Duplicate_Element` and leave the
  sequence unchanged.  The `permute` program rejects such input with a
  clear error and a non-zero exit status, before calling the generic.
  An empty or one-element sequence is accepted.  With `n` unique
  elements the visit count for a given k is `P(n, k)`; for the default
  k = n that is `n!`, and for `-A` it is the sum of `P(n, k)` over k = 1 .. n.

Arrays (`String`), `Unbounded_String`, and bounded or unbounded
`Vectors` satisfy the access requirements and can be instantiated
directly, provided their elements are unique at generation time.

`Ada.Containers.Doubly_Linked_Lists` do not: there is no O(1) index, and
an in-place swap of two positions would have to walk the list.  Sets and
maps are not linear sequences.  To permute the elements of a list, copy
them into a vector or array, generate, and copy back if needed.
