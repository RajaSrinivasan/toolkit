package body Unbounded_String_Ops is

   function First (Seq : Unbounded_String) return Positive is
      pragma Unreferenced (Seq);
   begin
      return 1;
   end First;

   procedure Replace_Element
     (Seq   : in out Unbounded_String;
      Index : Positive;
      Item  : Character)
   is
   begin
      Ada.Strings.Unbounded.Replace_Element (Seq, Index, Item);
   end Replace_Element;

end Unbounded_String_Ops;
