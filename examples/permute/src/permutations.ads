-- Generate all permutations of an indexable, mutable sequence.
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
--   * In-place mutation through Replace_Element.  Generation rearranges
--     the existing elements; it never changes Length.
--   * An element ordering "<" that is a strict weak order.  This is a
--     package formal, so it must be supplied at instantiation.  It is
--     used only by the lexicographic generator (Generate) to sort and
--     to step to the next distinct permutation.  Heap and SJT do not
--     consult "<"; they treat elements as distinct by position.  Two
--     elements are considered equal for lex purposes when neither
--     A < B nor B < A.  There is no formal "=".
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
-- Three generators share the same Visit callback:
--
--   Generate       Lexicographic next-permutation (Narayana Pandita).
--                  This is the primary generator.  It first sorts Seq
--                  into nondecreasing order, then visits each *distinct*
--                  permutation in lexicographic order.  Duplicate
--                  elements are not repeated; the visit count is the
--                  multinomial n! / (n1! n2! ... nk!).  The first
--                  permutation is the sorted sequence and the last is
--                  the reverse-sorted sequence, regardless of the
--                  original input order.
--
--   Generate_Heap  Iterative Heap's algorithm.  Starts from Seq as given
--                  (no sort) and emits all n! arrangements, including
--                  repeats when there are duplicate elements.  The first
--                  permutation is the input itself.
--
--   Generate_SJT   Iterative Steinhaus-Johnson-Trotter, with a direction
--                  bit per element.  Starts from Seq as given (no sort)
--                  and emits all n! arrangements, including duplicates.
--                  The first permutation is the input itself.
--                  Consecutive visits differ by a single adjacent
--                  transposition.  Mobility is decided by a unique rank
--                  (1..n) so equal values still produce n! visits.
--                  Classic full scans are used; Even's speedup is not
--                  applied.
--
-- Is_First is True on the first visit.  Is_Last is True on the last
-- visit (lookahead for lex and SJT; a comparison with n! for Heap).
-- Visit may set Stop to True to abandon the rest; Seq is then left as
-- the permutation just visited.  On a normal return, Seq is the last
-- permutation.  Swap_Count is the number of element swaps performed by
-- the most recent Generate* call (including the initial sort for lex).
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
   with function "<" (Left, Right : Element_Type) return Boolean is <>;
package Permutations is

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate (Seq : in out Sequence);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_Heap (Seq : in out Sequence);

   generic
      with procedure Visit
        (Seq      : Sequence;
         Is_First : Boolean;
         Is_Last  : Boolean;
         Count    : Positive;
         Stop     : in out Boolean);
   procedure Generate_SJT (Seq : in out Sequence);

   function Swap_Count return Natural;

end Permutations;
