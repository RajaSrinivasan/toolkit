with Ada.Characters.Handling;
with Cloner_Util; use Cloner_Util;

package body Cloner_Macros is

   function Name_Of (M : Macro) return String is (M.Name (1 .. M.N_Len));

   function Valid_Name (Name : String) return Boolean is
   begin
      if Name'Length = 0 or else Name'Length > 64 then
         return False;
      end if;
      if not (Ada.Characters.Handling.Is_Letter (Name (Name'First))
              or else Name (Name'First) = '_')
      then
         return False;
      end if;
      for C of Name loop
         if not (Ada.Characters.Handling.Is_Alphanumeric (C) or else C = '_')
           or else Character'Pos (C) > 127
         then
            return False;
         end if;
      end loop;
      return True;
   end Valid_Name;

   function Reserved (Name : String) return Boolean is
     (Name in "line" | "filename" | "rename" | "remove" | "string"
        | "os" | "pathlib" | "sys" | "print");

   procedure Set (List : in out Macro_List; Name : String; Value : String) is
   begin
      if not Valid_Name (Name) then
         raise Cloner_Error with "invalid macro name: " & Name;
      end if;
      if Reserved (Name) then
         raise Cloner_Error with "macro name " & Name & " is reserved";
      end if;
      if Value'Length > 4096 then
         raise Cloner_Error with "macro value too long: " & Name;
      end if;
      for I in 1 .. Natural (List.Length) loop
         declare
            M : Macro := List.Element (I);
         begin
            if Name_Of (M) = Name then
               M.Value (1 .. Value'Length) := Value;
               M.V_Len := Value'Length;
               List.Replace_Element (I, M);
               return;
            end if;
         end;
      end loop;
      declare
         M : Macro;
      begin
         M.Name (1 .. Name'Length) := Name;
         M.N_Len := Name'Length;
         M.Value (1 .. Value'Length) := Value;
         M.V_Len := Value'Length;
         List.Append (M);
      end;
   end Set;

   function Has (List : Macro_List; Name : String) return Boolean is
   begin
      for I in 1 .. Natural (List.Length) loop
         if Name_Of (List.Element (I)) = Name then
            return True;
         end if;
      end loop;
      return False;
   end Has;

   function Value (List : Macro_List; Name : String) return String is
   begin
      for I in 1 .. Natural (List.Length) loop
         declare
            M : constant Macro := List.Element (I);
         begin
            if Name_Of (M) = Name then
               return M.Value (1 .. M.V_Len);
            end if;
         end;
      end loop;
      return "";
   end Value;

   procedure Add_Argument (List : in out Macro_List; Arg : String) is
   begin
      for I in Arg'Range loop
         if Arg (I) = '=' then
            if I = Arg'First then
               raise Cloner_Error with "--macro needs NAME=VALUE, got " & Arg;
            end if;
            Set (List, Arg (Arg'First .. I - 1), Arg (I + 1 .. Arg'Last));
            return;
         end if;
      end loop;
      raise Cloner_Error with "--macro needs NAME=VALUE, got " & Arg;
   end Add_Argument;

end Cloner_Macros;
