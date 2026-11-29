with Character_Vector_Ops;
with Character_Vectors;
with Permutations;

-- Library-level instantiation of Permutations for a bounded vector
-- of Character.
package Character_Vector_Permutations is new Permutations
  (Element_Type    => Character,
   Index_Type      => Positive,
   Sequence        => Character_Vectors.Vector,
   Length          => Character_Vector_Ops.Length,
   First           => Character_Vector_Ops.First,
   Element         => Character_Vector_Ops.Element,
   Create          => Character_Vector_Ops.Create,
   Replace_Element => Character_Vector_Ops.Replace_Element);
