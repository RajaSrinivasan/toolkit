with Character_Vectors;

-- Accessors that present a Character_Vectors.Vector as an indexable
-- sequence for Permutations.  Length is converted from Count_Type
-- to Natural.  Element and Replace_Element are the container primitives.
package Character_Vector_Ops is

   function Length (Seq : Character_Vectors.Vector) return Natural
   is (Natural (Seq.Length));

   -- Only called when Length (Seq) > 0.
   function First (Seq : Character_Vectors.Vector) return Positive
   is (Seq.First_Index);

   function Element
     (Seq : Character_Vectors.Vector; Index : Positive) return Character
   is (Character_Vectors.Element (Seq, Index));

   procedure Replace_Element
     (Seq   : in out Character_Vectors.Vector;
      Index : Positive;
      Item  : Character);

   function Create (Count : Natural) return Character_Vectors.Vector;

end Character_Vector_Ops;
