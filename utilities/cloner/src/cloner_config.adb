with Ada.Directories;

with TOML; use TOML;
with TOML.File_IO;

with Cloner_Util; use Cloner_Util;

package body Cloner_Config is

   function Config_Path return String is
     (Ada.Directories.Compose (Executable_Dir, "cloner.toml"));

   function Str (V : TOML.TOML_Value; Key : String) return String is
   begin
      if V.Has (Key) and then V.Get (Key).Kind = TOML.TOML_String then
         return V.Get (Key).As_String;
      end if;
      return "";
   end Str;

   function Load return Catalog is
      Path : constant String := Config_Path;
      C    : Catalog;
   begin
      C.File := To_Unbounded_String (Path);
      if not Ada.Directories.Exists (Path) then
         raise Cloner_Error with "config file " & Path & " not found"
           & " (cloner.toml is read from the directory of the cloner binary)";
      end if;
      declare
         R : constant TOML.Read_Result := TOML.File_IO.Load_File (Path);
      begin
         if not R.Success then
            raise Cloner_Error with Path & ": " & TOML.Format_Error (R);
         end if;
         if not R.Value.Has ("templates") then
            return C;
         end if;
         declare
            T : constant TOML.TOML_Value := R.Value.Get ("templates");
         begin
            if T.Kind /= TOML.TOML_Array then
               raise Cloner_Error with Path & ": templates must be [[templates]] entries";
            end if;
            for I in 1 .. T.Length loop
               declare
                  E : constant TOML.TOML_Value := T.Item (I);
                  X : Template_Entry;
               begin
                  X.Name := To_Unbounded_String (Str (E, "name"));
                  X.Repo := To_Unbounded_String (Str (E, "repo"));
                  X.Path := To_Unbounded_String (Str (E, "path"));
                  if Length (X.Name) = 0 or else Length (X.Repo) = 0 then
                     raise Cloner_Error with Path & ": template entry"
                       & Integer'Image (I) & " needs name and repo";
                  end if;
                  if E.Has ("default") then
                     if E.Get ("default").Kind /= TOML.TOML_Boolean then
                        raise Cloner_Error with Path & ": default must be true or false";
                     end if;
                     X.Is_Default := E.Get ("default").As_Boolean;
                  end if;
                  if Find (C, To_String (X.Name)) /= 0 then
                     raise Cloner_Error with Path & ": duplicate template name "
                       & To_String (X.Name);
                  end if;
                  C.Entries.Append (X);
                  if X.Is_Default then
                     if C.Default /= 0 then
                        raise Cloner_Error with Path
                          & ": more than one template is marked default";
                     end if;
                     C.Default := Natural (C.Entries.Length);
                  end if;
               end;
            end loop;
         end;
      end;
      return C;
   end Load;

   function Find (C : Catalog; Name : String) return Natural is
   begin
      for I in 1 .. Natural (C.Entries.Length) loop
         if To_String (C.Entries.Element (I).Name) = Name then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

end Cloner_Config;
