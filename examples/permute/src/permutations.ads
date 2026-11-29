-- Generate all permutations of an unconstrained array sequence.
--
-- Three generators share the same Visit callback:
--
--   Generate       Lexicographic next-permutation (Narayana Pandita).
--                  This is the primary generator. It first sorts Seq
--                  into nondecreasing order, then visits each *distinct*
--                  permutation in lexicographic order. Duplicate elements
--                  are not repeated; the visit count is the multinomial
--                  n! / (n1! n2! ... nk!). The first permutation is the
--                  sorted sequence and the last is the reverse-sorted
--                  sequence, regardless of the original input order.
--
--   Generate_Heap  Iterative Heap's algorithm. Starts from Seq as given
--                  (no sort) and emits all n! arrangements, including
--                  repeats when there are duplicate elements. The first
--                  permutation is the input itself.
--
--   Generate_SJT   Iterative Steinhaus-Johnson-Trotter, with a direction
--                  bit per element. Starts from Seq as given (no sort)
--                  and emits all n! arrangements, including duplicates.
--                  The first permutation is the input itself. Consecutive
--                  visits differ by a single adjacent transposition.
--                  Mobility is decided by a unique rank (1..n) so equal
--                  values still produce n! visits. Classic full scans
--                  are used; Even's speedup is not applied.
--
-- Is_First is True on the first visit. Is_Last is True on the last visit
-- (lookahead for lex and SJT; a comparison with n! for Heap). Visit may
-- set Stop to True to abandon the rest; Seq is then left as the
-- permutation just visited. On a normal return, Seq is the last
-- permutation. Swap_Count is the number of element swaps performed by
-- the most recent Generate* call (including the initial sort for lex).

generic
   type Element_Type is private;
   type Index_Type is (<>);
   type Sequence is array (Index_Type range <>) of Element_Type;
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
