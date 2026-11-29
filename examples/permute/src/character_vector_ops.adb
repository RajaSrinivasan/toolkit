package body Character_Vector_Ops is

   procedure Replace_Element
     (Seq   : in out Character_Vectors.Vector;
      Index : Positive;
      Item  : Character)
   is
   begin
      Character_Vectors.Replace_Element (Seq, Index, Item);
   end Replace_Element;

end Character_Vector_Ops;
