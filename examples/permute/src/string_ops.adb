package body String_Ops is

   procedure Replace_Element
     (Seq : in out String; Index : Positive; Item : Character)
   is
   begin
      Seq (Index) := Item;
   end Replace_Element;

end String_Ops;
