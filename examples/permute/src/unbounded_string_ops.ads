with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

-- Accessors that present Unbounded_String as an indexable sequence
-- for Permutations.  Length, Element, and Replace_Element are the
-- standard operations; First is always 1 when the string is not empty.
package Unbounded_String_Ops is

   function Length (Seq : Unbounded_String) return Natural
   is (Ada.Strings.Unbounded.Length (Seq));

   function First (Seq : Unbounded_String) return Positive;

   function Element
     (Seq : Unbounded_String; Index : Positive) return Character
   is (Ada.Strings.Unbounded.Element (Seq, Index));

   procedure Replace_Element
     (Seq   : in out Unbounded_String;
      Index : Positive;
      Item  : Character);

   function Create (Count : Natural) return Unbounded_String;

end Unbounded_String_Ops;
