with Permutations;
with String_Ops;

-- Library-level instantiation of Permutations for String.
package String_Permutations is new Permutations
  (Element_Type    => Character,
   Index_Type      => Positive,
   Sequence        => String,
   Length          => String_Ops.Length,
   First           => String_Ops.First,
   Element         => String_Ops.Element,
   Create          => String_Ops.Create,
   Replace_Element => String_Ops.Replace_Element);
