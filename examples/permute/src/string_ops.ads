-- Accessors that present String as an indexable sequence for Permutations.
package String_Ops is

   function Length (Seq : String) return Natural is (Seq'Length);

   -- Only called when Length (Seq) > 0, so 'First is a valid Positive.
   function First (Seq : String) return Positive is (Seq'First);

   function Element (Seq : String; Index : Positive) return Character
   is (Seq (Index));

   procedure Replace_Element
     (Seq : in out String; Index : Positive; Item : Character);

   function Create (Count : Natural) return String;

end String_Ops;
