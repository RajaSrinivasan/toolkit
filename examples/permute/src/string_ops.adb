package body String_Ops is

   procedure Replace_Element
     (Seq : in out String; Index : Positive; Item : Character)
   is
   begin
      Seq (Index) := Item;
   end Replace_Element;

   function Create (Count : Natural) return String is
   begin
      if Count = 0 then
         return "";
      end if;
      declare
         S : constant String (1 .. Count) := [others => Character'First];
      begin
         return S;
      end;
   end Create;

end String_Ops;
