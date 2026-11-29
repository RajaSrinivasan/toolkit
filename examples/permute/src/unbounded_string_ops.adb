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

   function Create (Count : Natural) return Unbounded_String is
   begin
      if Count = 0 then
         return Null_Unbounded_String;
      end if;
      return To_Unbounded_String (String'(1 .. Count => Character'First));
   end Create;

end Unbounded_String_Ops;
