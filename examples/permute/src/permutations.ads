-- Generate k-permutations of an indexable, mutable sequence of unique
-- elements, and (optionally) every length k = 1 .. n.
--
-- Formal types and operations
-- ---------------------------
-- Sequence may be definite or indefinite (`type Sequence (<>) is private`),
-- so a single generic covers unconstrained arrays (String), definite
-- private types (Unbounded_String), and discriminated containers
-- (Ada.Containers.Bounded_Vectors.Vector).
--
-- Required of every actual sequence:
--   * Random access by a discrete Index_Type.  The populated indices
--     must be the contiguous range First (Seq) .. First (Seq) + Length - 1
--     whenever Length > 0.  First is never called on an empty sequence
--     (so it need not be defined for Length = 0; in particular this
--     avoids Positive'Last issues with an empty String's 'Last = 0).
--   * In-place mutation through Replace_Element.  Generation never
--     changes the length of the *source* sequence.
--   * Create (Count) returns a new sequence of the given length, whose
--     elements will be overwritten with Replace_Element.  For Count > 0,
--     First of the result is a valid index and the index range is
--     contiguous.  Visit receives these k-length arrangements, not the
--     original source.
--   * An element ordering "<" that is a strict weak order.  This is a
--     package formal, so it must be supplied at instantiation.  It is
--     used by the lexicographic generator to sort and to step, and by
--     the uniqueness check (two elements are considered equal when
--     neither A < B nor B < A).  Heap and SJT do not consult "<" while
--     generating.  There is no formal "=".
--   * Unique elements.  This is a precondition of every Generate*
--     call: no two positions may hold equivalent elements.  An empty
--     or singleton sequence is vacuously unique.  If the precondition
--     is violated, the generators raise Duplicate_Element and leave
--     the source Seq unchanged.
--
-- Definition
-- ----------
-- A k-permutation of a sequence of n unique elements is an arrangement
-- of k of those elements (order matters, no repetition).  The count is
--
--   P(n, k) = n! / (n-k)!     for 0 <= k <= n,  with P(n, 0) = 1
--
-- (function Arrangements).  Generators accept k in 1 .. n; k = 0 or
-- k > n raises Invalid_K.  Generate (Seq) is the default k = n, i.e.
-- the n! permutations of the full sequence.  Generate_K selects one
-- length.  Generate_All emits every length k = 1 .. n, for a total of
--
--   sum_{k=1..n} P(n, k)
--
-- For n = 3 (sequence abc):
--   P(3, 1) = 3      a, b, c
--   P(3, 2) = 6      ab, ac, ba, bc, ca, cb   (lex order of arrangements)
--   P(3, 3) = 6      abc, acb, bac, bca, cab, cba
--   all lengths      15
--
-- In all-lengths mode, Is_First and Is_Last (and Visit's Count) apply
-- to each k separately: they mark the first and last k-permutation of
-- that length, not the first and last of the entire run.  Count runs
-- 1 .. P(n, k) within each length.
--
-- What is *not* supported
-- -----------------------
-- Arbitrary iterable containers are not accepted.  Doubly_Linked_Lists
-- have no O(1) index and cannot swap two positions in place without
-- walking the list.  Sets and maps are not linear sequences (and maps
-- are keyed, not arranged as a single indexable range).  To permute the
-- elements of a list, copy them into a vector or array, generate, and
-- copy back.  Vectors (bounded or unbounded) and arrays work directly;
-- this example instantiates String, Unbounded_String, and a bounded
-- vector of Character.  See README.md.
--
-- Generators
-- ----------
-- Three families share the same Visit callback.  Visit's Seq argument
-- is the current k-length arrangement.
--
--   Generate / Generate_K / Generate_All
--                  Lexicographic order of the arrangements themselves
--                  (primary).  Elements are sorted once; the first
--                  k-permutation is the k smallest elements in order,
--                  and the last is the k largest in reverse order.
--
--   Generate_Heap / Generate_Heap_K / Generate_Heap_All
--                  k-subsets of *positions* are enumerated in
--                  lexicographic order; each subset is then permuted
--                  with iterative Heap's algorithm.  For k = n there
--                  is one subset (the whole sequence) and the first
--                  permutation is the input itself.  For k < n the
--                  order generally differs from lex order of the
--                  arrangements.
--
--   Generate_SJT / Generate_SJT_K / Generate_SJT_All
--                  The same k-subset enumeration, then iterative
--                  Steinhaus-Johnson-Trotter on each subset.
--                  Consecutive visits within a subset differ by one
--                  adjacent transposition.  Mobility uses a unique
--                  rank (1..k).  Classic full scans; Even's speedup
--                  is not applied.
--
-- The source Seq is left unchanged.  Swap_Count is the number of
-- element swaps performed by the most recent Generate* call (including
-- the initial sort for lex).  For Generate_*_All it is the total over
-- every k.  Visit may set Stop to True to abandon the rest of the
-- current generator (including later k values in an All run).
--
-- Library-level instantiations live in their own units:
--   String_Permutations, Unbounded_String_Permutations, and
--   Character_Vector_Permutations.

generic
   type Element_Type is private;
   type Index_Type is (<>);
   type Sequence (<>) is private;
   with function Length (Seq : Sequence) return Natural;
   with function First (Seq : Sequence) return Index_Type;
   with function Element
     (Seq : Sequence; Index : Index_Type) return Element_Type;
   with procedure Replace_Element
     (Seq   : in out Sequence;
      Index : Index_Type;
      Item  : Element_Type);
   with function Create (Count : Natural) return Sequence;
   with function "<" (Left, Right : Element_Type) return Boolean is <>;
package Permutations is

   Duplicate_Element : exception;
   -- Raised when two positions of the source hold equivalent elements
   -- (neither A < B nor B < A).  The source is left unchanged.

   Invalid_K : exception;
   -- Raised by Arrangements and the Generate_*_K procedures when
   -- K > N, and by the Generate_*_K procedures when K = 0.

   function Arrangements (N, K : Natural) return Long_Long_Integer;
   -- P(N, K) = N! / (N-K)!  for 0 <= K <= N, with P(N, 0) = 1.
   -- Raises Invalid_K if K > N.

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate (Seq : Sequence);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_K (Seq : Sequence; K : Positive);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_All (Seq : Sequence);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_Heap (Seq : Sequence);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_Heap_K (Seq : Sequence; K : Positive);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_Heap_All (Seq : Sequence);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_SJT (Seq : Sequence);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_SJT_K (Seq : Sequence; K : Positive);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_SJT_All (Seq : Sequence);

   function Swap_Count return Natural;

end Permutations;
