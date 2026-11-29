with Ada.Strings.Unbounded;
with Permutations;
with Unbounded_String_Ops;

-- Library-level instantiation of Permutations for Unbounded_String
-- (a sequence of Character, not a permutation of Unbounded_String
-- values).
package Unbounded_String_Permutations is new Permutations
  (Element_Type    => Character,
   Index_Type      => Positive,
   Sequence        => Ada.Strings.Unbounded.Unbounded_String,
   Length          => Unbounded_String_Ops.Length,
   First           => Unbounded_String_Ops.First,
   Element         => Unbounded_String_Ops.Element,
   Create          => Unbounded_String_Ops.Create,
   Replace_Element => Unbounded_String_Ops.Replace_Element);
