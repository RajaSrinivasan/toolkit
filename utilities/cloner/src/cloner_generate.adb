with Ada.Calendar;
with Ada.Calendar.Formatting;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;

with TOML;
with TOML.File_IO;

with Git;

with Cloner_Directives;

package body Cloner_Generate is

   use Ada.Directories;

   function Year_Now return String is
     (Trim (Integer'Image (Integer (Ada.Calendar.Formatting.Year (Ada.Calendar.Clock)))));

   function Is_Local (Repo : String) return Boolean is
     (Exists (Repo));

   function Skipped (N : String) return Boolean is
     (N in ".git" | "obj" | "bin" | "alire" | "config");
   --  Version-control data and build output of the template are not copied.

   procedure Copy_Tree (From : String; To : String) is
      --  Copy a directory tree, skipping .git. Symlinks are copied as files.
      S : Search_Type;
      E : Directory_Entry_Type;
   begin
      if not Exists (To) then
         Create_Path (To);
      end if;
      Start_Search (S, From, "");
      while More_Entries (S) loop
         Get_Next_Entry (S, E);
         declare
            N : constant String := Simple_Name (E);
         begin
            if N /= "." and then N /= ".." and then not Skipped (N) then
               if Kind (E) = Directory then
                  Copy_Tree (Compose (From, N), Compose (To, N));
               else
                  Write_File (Compose (To, N), Read_File (Full_Name (E)));
               end if;
            end if;
         end;
      end loop;
      End_Search (S);
   end Copy_Tree;

   procedure Collect
     (Root   : String;
      Rel    : String;
      Macros : Macro_List;
      Keep   : Boolean;
      Tree   : in out Rendered_Tree)
   is
      S : Search_Type;
      E : Directory_Entry_Type;
      Dir : constant String := Join (Root, Rel);
   begin
      Start_Search (S, Dir, "");
      while More_Entries (S) loop
         Get_Next_Entry (S, E);
         declare
            N : constant String := Simple_Name (E);
            Child : constant String := (if Rel = "" then N else Rel & "/" & N);
         begin
            if N /= "." and then N /= ".." and then not Skipped (N) then
               if Kind (E) = Directory then
                  Tree.Dirs.Append (Child);
                  Collect (Root, Child, Macros, Keep, Tree);
               else
                  declare
                     Content : constant String := Read_File (Full_Name (E));
                     F : Rendered_File;
                  begin
                     F.Path := To_Unbounded_String (Child);
                     if Is_Binary (Content)
                       or else not Cloner_Directives.Has_Directive (Child, Content)
                     then
                        F.Content := To_Unbounded_String (Content);
                     else
                        declare
                           R : Cloner_Directives.File_Result;
                        begin
                           Cloner_Directives.Process (Child, Content, Macros, Keep, R);
                           if R.Remove then
                              goto Skip;
                           end if;
                           F.Content := R.Content;
                           if Length (R.Rename) > 0 then
                              declare
                                 New_Name : constant String := To_String (R.Rename);
                                 Slash : Natural := 0;
                              begin
                                 for I in reverse Child'Range loop
                                    if Child (I) = '/' then
                                       Slash := I;
                                       exit;
                                    end if;
                                 end loop;
                                 if Slash = 0 then
                                    F.Path := To_Unbounded_String (New_Name);
                                 else
                                    F.Path := To_Unbounded_String
                                      (Child (Child'First .. Slash) & New_Name);
                                 end if;
                              end;
                           end if;
                        end;
                     end if;
                     for I in 1 .. Natural (Tree.Files.Length) loop
                        if Tree.Files.Element (I).Path = F.Path then
                           raise Cloner_Error with "rename conflict: "
                             & To_String (F.Path) & " would be written twice";
                        end if;
                     end loop;
                     Tree.Files.Append (F);
                     <<Skip>>
                     null;
                  end;
               end if;
            end if;
         end;
      end loop;
      End_Search (S);
   end Collect;

   procedure Fetch (E : Template_Entry; Tree : out Rendered_Tree;
                    Macros : Macro_List; Keep : Boolean)
   is
      Repo : constant String := To_String (E.Repo);
      Sub  : constant String := To_String (E.Path);
      Work : constant String := Temp_Dir;
      Source : Unbounded_String;
   begin
      Tree := (Files => <>, Dirs => <>, Commit => Null_Unbounded_String);
      if Is_Local (Repo) then
         Source := To_Unbounded_String (Join (Full_Name (Repo), Sub));
      else
         declare
            Args : Path_List;
            R : Run_Result;
         begin
            Args.Append ("clone");
            Args.Append ("--depth");
            Args.Append ("1");
            Args.Append ("--quiet");
            Args.Append (Repo);
            Args.Append (Join (Work, "repo"));
            R := Run ("git", Args);
            if R.Status /= 0 then
               Delete_Tree (Work);
               raise Cloner_Error with "cannot clone " & Repo;
            end if;
            Source := To_Unbounded_String (Join (Join (Work, "repo"), Sub));
         end;
      end if;

      if not Exists (To_String (Source))
        or else Kind (To_String (Source)) /= Directory
      then
         Delete_Tree (Work);
         raise Cloner_Error with "template directory not found: " & To_String (Source);
      end if;

      declare
         Copy : constant String := Join (Work, "tree");
      begin
         Copy_Tree (To_String (Source), Copy);
         if Exists (Join (To_String (Source), ".git"))
           or else Exists (Repo & "/.git")
         then
            begin
               Tree.Commit := To_Unbounded_String
                 (Trim (Git.AbbrevCommitId (To_String (Source))));
            exception
               when others =>
                  null;
            end;
         end if;
         Collect (Copy, "", Macros, Keep, Tree);
      end;
      Delete_Tree (Work);
   exception
      when others =>
         if Exists (Work) then
            Delete_Tree (Work);
         end if;
         raise;
   end Fetch;

   function Stamp_Text
     (Name     : String;
      Template : String;
      E        : Template_Entry;
      Macros   : Macro_List;
      Commit   : String;
      Files    : Rendered_List;
      Root     : String) return String
   is
      S : Unbounded_String;

      function Q (V : String) return String is
         R : Unbounded_String;
      begin
         Append (R, '"');
         for C of V loop
            if C = '"' or else C = '\' then
               Append (R, '\');
            end if;
            Append (R, C);
         end loop;
         Append (R, '"');
         return To_String (R);
      end Q;
   begin
      Append (S, "name = " & Q (Name) & ASCII.LF);
      Append (S, "template = " & Q (Template) & ASCII.LF);
      Append (S, "source_git = " & Q (To_String (E.Repo)) & ASCII.LF);
      Append (S, "source_path = " & Q (To_String (E.Path)) & ASCII.LF);
      Append (S, "created_commit = " & Q (Commit) & ASCII.LF & ASCII.LF);
      Append (S, "[macros]" & ASCII.LF);
      for I in 1 .. Natural (Macros.Length) loop
         declare
            M : constant Macro := Macros.Element (I);
         begin
            Append (S, M.Name (1 .. M.N_Len) & " = "
                    & Q (M.Value (1 .. M.V_Len)) & ASCII.LF);
         end;
      end loop;
      for I in 1 .. Natural (Files.Length) loop
         declare
            P : constant String := To_String (Files.Element (I).Path);
         begin
            Append (S, ASCII.LF & "[[files]]" & ASCII.LF);
            Append (S, "path = " & Q (P) & ASCII.LF);
            Append (S, "sha256 = " & Q (SHA256 (Join (Root, P))) & ASCII.LF);
         end;
      end loop;
      return To_String (S);
   end Stamp_Text;

   procedure Resolve
     (C        : Catalog;
      Template : String;
      Index    : out Natural)
   is
   begin
      if Template /= "" then
         Index := Find (C, Template);
         if Index = 0 then
            raise Cloner_Error with "unknown template: " & Template;
         end if;
      elsif C.Default /= 0 then
         Index := C.Default;
      else
         declare
            Names : Unbounded_String;
         begin
            for I in 1 .. Natural (C.Entries.Length) loop
               if I > 1 then
                  Append (Names, ", ");
               end if;
               Append (Names, C.Entries.Element (I).Name);
            end loop;
            raise Cloner_Error with
              "no template named and no default template; templates: "
              & To_String (Names);
         end;
      end if;
   end Resolve;

   procedure Create
     (Name     : String;
      Dest     : String;
      Template : String;
      Macros   : Macro_List;
      Keep     : Boolean)
   is
      C : constant Catalog := Load;
      Index : Natural;
      Target : constant String := (if Dest = "" then Name else Dest);
      M : Macro_List := Macros;
      Tree : Rendered_Tree;
      Created : Boolean := False;
   begin
      Resolve (C, Template, Index);
      declare
         E : constant Template_Entry := C.Entries.Element (Index);
      begin
         if Exists (Target) then
            raise Cloner_Error with "destination " & Target
              & " already exists; not overwritten";
         end if;
         Set (M, "name", Name);
         if not Has (M, "template") then
            Set (M, "template", To_String (E.Name));
         end if;
         if not Has (M, "year") then
            Set (M, "year", Year_Now);
         end if;
         Fetch (E, Tree, M, Keep);
         Create_Path (Target);
         Created := True;
         for I in 1 .. Natural (Tree.Dirs.Length) loop
            declare
               D : constant String := Join (Target, Tree.Dirs.Element (I));
            begin
               if not Exists (D) then
                  Create_Path (D);
               end if;
            end;
         end loop;
         for I in 1 .. Natural (Tree.Files.Length) loop
            declare
               F : constant Rendered_File := Tree.Files.Element (I);
            begin
               Write_File (Join (Target, To_String (F.Path)), To_String (F.Content));
            end;
         end loop;
         Write_File (Join (Target, ".cloner.toml"),
                     Stamp_Text (Name, To_String (E.Name), E, M,
                                 To_String (Tree.Commit), Tree.Files, Target));
         Put_Line ("Created " & Target & " from template " & To_String (E.Name));
      end;
   exception
      when others =>
         if Created and then Exists (Target) then
            Delete_Tree (Target);
         end if;
         raise;
   end Create;

   --  Stamp reading

   type Stamp is record
      Name     : Unbounded_String;
      Template : Unbounded_String;
      Macros   : Macro_List;
      Paths    : Path_List;
      Hashes   : Path_List;
   end record;

   function Read_Stamp (Project : String) return Stamp is
      Path : constant String := Join (Project, ".cloner.toml");
      S : Stamp;
   begin
      if not Exists (Path) then
         raise Cloner_Error with Project
           & " was not created by cloner (no .cloner.toml)";
      end if;
      declare
         R : constant TOML.Read_Result := TOML.File_IO.Load_File (Path);
      begin
         if not R.Success then
            raise Cloner_Error with Path & ": " & TOML.Format_Error (R);
         end if;
         if R.Value.Has ("name") then
            S.Name := To_Unbounded_String (R.Value.Get ("name").As_String);
         end if;
         if R.Value.Has ("template") then
            S.Template := To_Unbounded_String (R.Value.Get ("template").As_String);
         end if;
         if R.Value.Has ("macros") then
            declare
               T : constant TOML.TOML_Value := R.Value.Get ("macros");
               K : constant TOML.Key_Array := T.Keys;
            begin
               for I in K'Range loop
                  declare
                     Key : constant String := To_String (K (I));
                  begin
                     Set (S.Macros, Key, T.Get (Key).As_String);
                  end;
               end loop;
            end;
         end if;
         if R.Value.Has ("files") then
            declare
               T : constant TOML.TOML_Value := R.Value.Get ("files");
            begin
               for I in 1 .. T.Length loop
                  declare
                     F : constant TOML.TOML_Value := T.Item (I);
                  begin
                     S.Paths.Append (F.Get ("path").As_String);
                     S.Hashes.Append (F.Get ("sha256").As_String);
                  end;
               end loop;
            end;
         end if;
      end;
      return S;
   end Read_Stamp;

   function Stamp_Hash (S : Stamp; Path : String) return String is
   begin
      for I in 1 .. Natural (S.Paths.Length) loop
         if S.Paths.Element (I) = Path then
            return S.Hashes.Element (I);
         end if;
      end loop;
      return "";
   end Stamp_Hash;

   procedure Set_Stamp_Hash (S : in out Stamp; Path : String; Hash : String) is
   begin
      for I in 1 .. Natural (S.Paths.Length) loop
         if S.Paths.Element (I) = Path then
            S.Hashes.Replace_Element (I, Hash);
            return;
         end if;
      end loop;
      S.Paths.Append (Path);
      S.Hashes.Append (Hash);
   end Set_Stamp_Hash;

   procedure Write_Stamp (Project : String; S : Stamp; E : Template_Entry;
                          Commit : String)
   is
      Files : Rendered_List;
   begin
      for I in 1 .. Natural (S.Paths.Length) loop
         Files.Append (Rendered_File'(To_Unbounded_String (S.Paths.Element (I)),
                                      Null_Unbounded_String));
      end loop;
      --  Recompute hashes only for files that exist; keep recorded hash otherwise.
      declare
         Text : Unbounded_String;
         function Q (V : String) return String is ('"' & V & '"');
      begin
         Append (Text, "name = " & Q (To_String (S.Name)) & ASCII.LF);
         Append (Text, "template = " & Q (To_String (S.Template)) & ASCII.LF);
         Append (Text, "source_git = " & Q (To_String (E.Repo)) & ASCII.LF);
         Append (Text, "source_path = " & Q (To_String (E.Path)) & ASCII.LF);
         Append (Text, "created_commit = " & Q (Commit) & ASCII.LF & ASCII.LF);
         Append (Text, "[macros]" & ASCII.LF);
         for I in 1 .. Natural (S.Macros.Length) loop
            declare
               M : constant Macro := S.Macros.Element (I);
            begin
               Append (Text, M.Name (1 .. M.N_Len) & " = "
                       & Q (M.Value (1 .. M.V_Len)) & ASCII.LF);
            end;
         end loop;
         for I in 1 .. Natural (S.Paths.Length) loop
            Append (Text, ASCII.LF & "[[files]]" & ASCII.LF);
            Append (Text, "path = " & Q (S.Paths.Element (I)) & ASCII.LF);
            Append (Text, "sha256 = " & Q (S.Hashes.Element (I)) & ASCII.LF);
         end loop;
         Write_File (Join (Project, ".cloner.toml"), To_String (Text));
      end;
   end Write_Stamp;

   procedure Update
     (Project  : String;
      Template : String;
      New_Files : Boolean;
      Replace  : Boolean;
      Force    : Boolean;
      Macros   : Macro_List;
      Keep     : Boolean)
   is
      S : Stamp := Read_Stamp (Project);
      C : constant Catalog := Load;
      TName : constant String :=
        (if Template /= "" then Template else To_String (S.Template));
      Index : constant Natural := Find (C, TName);
      Tree : Rendered_Tree;
      Kept : Natural := 0;
   begin
      if New_Files = Replace then
         raise Cloner_Error with "update needs exactly one of --new-files or --replace";
      end if;
      if Force and then not Replace then
         raise Cloner_Error with "--force is only used with --replace";
      end if;
      if Index = 0 then
         raise Cloner_Error with "unknown template: " & TName;
      end if;
      declare
         E : constant Template_Entry := C.Entries.Element (Index);
         M : Macro_List := S.Macros;
      begin
         for I in 1 .. Natural (Macros.Length) loop
            declare
               X : constant Macro := Macros.Element (I);
            begin
               Set (M, X.Name (1 .. X.N_Len), X.Value (1 .. X.V_Len));
            end;
         end loop;
         Set (M, "name", To_String (S.Name));
         S.Macros := M;
         S.Template := To_Unbounded_String (TName);
         Fetch (E, Tree, M, Keep);

         for I in 1 .. Natural (Tree.Dirs.Length) loop
            declare
               D : constant String := Join (Project, Tree.Dirs.Element (I));
            begin
               if not Exists (D) then
                  Create_Path (D);
               end if;
            end;
         end loop;

         for I in 1 .. Natural (Tree.Files.Length) loop
            declare
               F : constant Rendered_File := Tree.Files.Element (I);
               P : constant String := To_String (F.Path);
               Dest : constant String := Join (Project, P);
            begin
               if not Exists (Dest) then
                  Write_File (Dest, To_String (F.Content));
                  Set_Stamp_Hash (S, P, SHA256 (Dest));
                  Put_Line ("added: " & P);
               elsif New_Files then
                  null;
               else
                  declare
                     Now : constant String := SHA256 (Dest);
                     Old : constant String := Stamp_Hash (S, P);
                  begin
                     if Now = Old or else Force then
                        Write_File (Dest, To_String (F.Content));
                        Set_Stamp_Hash (S, P, SHA256 (Dest));
                        Put_Line ("replaced: " & P);
                     else
                        Put_Line ("kept edited file: " & P);
                        Kept := Kept + 1;
                     end if;
                  end;
               end if;
            end;
         end loop;

         if Replace then
            for I in 1 .. Natural (S.Paths.Length) loop
               declare
                  P : constant String := S.Paths.Element (I);
                  Found : Boolean := False;
               begin
                  for J in 1 .. Natural (Tree.Files.Length) loop
                     if To_String (Tree.Files.Element (J).Path) = P then
                        Found := True;
                     end if;
                  end loop;
                  if not Found then
                     Put_Line ("no longer in template: " & P);
                  end if;
               end;
            end loop;
         end if;

         Write_Stamp (Project, S, E, To_String (Tree.Commit));
         if Kept > 0 then
            Put_Line (Trim (Natural'Image (Kept)) & " edited file(s) kept");
         end if;
      end;
   end Update;

end Cloner_Generate;
