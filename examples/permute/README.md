# permute

Generate all permutations of a short sequence.  The generic package
`Permutations` walks an indexable, mutable sequence and calls a `Visit`
callback for each permutation.  Lexicographic next-permutation is the
default (distinct permutations, first and last are the sorted extremes).
Iterative Heap and Steinhaus–Johnson–Trotter start from the input as
given and emit all `n!` arrangements.

## Build and run

From this directory:

```
alr build
../bin/permute [-a lex|heap|sjt] [-t string|ustring|vector] [-q] [-c] <string>
```

- `-a` / `--algorithm`  `lex` (default), `heap`, or `sjt`
- `-t` / `--type`       which library-level instantiation to use
  (`string` default, `ustring`, or `vector`)
- `-q` / `--quiet`      print only the FIRST/LAST (or BOTH) lines and the totals
- `-c` / `--compare`    run all three algorithms; print count, swaps, elapsed

Length 8–10 warns on stderr; length greater than 10 is refused
(`10!` is 3,628,800).  An empty argument is treated as `0! = 1`.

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
  SJT.  It is used only by the lexicographic generator, to sort and to
  skip duplicate keys.  Two elements are treated as equal when neither
  `A < B` nor `B < A`.  There is no formal `"="`.

Arrays (`String`), `Unbounded_String`, and bounded or unbounded
`Vectors` satisfy this and can be instantiated directly.

`Ada.Containers.Doubly_Linked_Lists` do not: there is no O(1) index, and
an in-place swap of two positions would have to walk the list.  Sets and
maps are not linear sequences.  To permute the elements of a list, copy
them into a vector or array, generate, and copy back if needed.
