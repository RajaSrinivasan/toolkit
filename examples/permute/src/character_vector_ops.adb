with Ada.Containers;

package body Character_Vector_Ops is

   procedure Replace_Element
     (Seq   : in out Character_Vectors.Vector;
      Index : Positive;
      Item  : Character)
   is
   begin
      Character_Vectors.Replace_Element (Seq, Index, Item);
   end Replace_Element;

   function Create (Count : Natural) return Character_Vectors.Vector is
      Cap : constant Ada.Containers.Count_Type :=
        Ada.Containers.Count_Type (Natural'Max (Count, 1));
      V   : Character_Vectors.Vector (Capacity => Cap);
   begin
      for I in 1 .. Count loop
         V.Append (Character'First);
      end loop;
      return V;
   end Create;

end Character_Vector_Ops;
