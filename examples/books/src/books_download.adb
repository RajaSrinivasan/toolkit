with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Text_IO; use Ada.Text_IO;

with GNATCOLL.JSON; use GNATCOLL.JSON;

with cmdtree.flags; use cmdtree.flags;

with Books_HTTP;
with Books_Search; use Books_Search;

package body Books_Download is

   function Trim (S : String) return String is
     (Ada.Strings.Fixed.Trim (S, Ada.Strings.Both));

   procedure Fail (Text : String; Status : out Exit_Code) is
   begin
      Put_Line (Standard_Error, "Error: " & Text);
      Status := Failure;
   end Fail;

   function Read_File (Path : String; Ok : out Boolean) return String is
      use Ada.Streams;
      File : Stream_IO.File_Type;
      Size : Stream_IO.Count;
   begin
      Stream_IO.Open (File, Stream_IO.In_File, Path);
      Size := Stream_IO.Size (File);
      declare
         Data : Stream_Element_Array (1 .. Stream_Element_Offset (Size));
         Last : Stream_Element_Offset;
      begin
         Stream_IO.Read (File, Data, Last);
         Stream_IO.Close (File);
         declare
            S : String (1 .. Natural (Last));
         begin
            for I in Data'First .. Last loop
               S (Natural (I)) := Character'Val (Data (I));
            end loop;
            Ok := True;
            return S;
         end;
      end;
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         Ok := False;
         return "";
   end Read_File;

   function Slug (Title : String) return String is
      Result : String (1 .. Natural'Min (Title'Length, 40));
      N      : Natural := 0;
      Dash   : Boolean := False;
   begin
      for C of Title loop
         exit when N = Result'Length;
         if Ada.Characters.Handling.Is_Alphanumeric (C)
           and then Character'Pos (C) < 128
         then
            N := N + 1;
            Result (N) := Ada.Characters.Handling.To_Lower (C);
            Dash := False;
         elsif N > 0 and then not Dash then
            N := N + 1;
            Result (N) := '-';
            Dash := True;
         end if;
      end loop;
      while N > 0 and then Result (N) = '-' loop
         N := N - 1;
      end loop;
      if N = 0 then
         return "book";
      end if;
      return Result (1 .. N);
   end Slug;

   function Safe_Id (Id : String) return Boolean is
   begin
      if Id'Length = 0 then
         return False;
      end if;
      for C of Id loop
         if not (Ada.Characters.Handling.Is_Alphanumeric (C)
                 or else C in '-' | '_' | '.')
           or else Character'Pos (C) >= 128
         then
            return False;
         end if;
      end loop;
      return True;
   end Safe_Id;

   type Outcome is (Saved, Skipped, Failed);

   procedure Fetch_One
     (URL    : String;
      Path   : String;
      Force  : Boolean;
      What   : String;
      Result : out Outcome)
   is
      R : Books_HTTP.Result;
   begin
      if Ada.Directories.Exists (Path) and then not Force then
         Put_Line (What & ": " & Path & " exists; not overwritten (use --force)");
         Result := Skipped;
         return;
      end if;
      Books_HTTP.Get_To_File (URL, Path, R);
      if R.Ok and then R.Status = 200 then
         Put_Line (What & ": saved " & Path);
         Result := Saved;
      elsif R.Ok then
         Put_Line (What & ": refused (HTTP" & Trim (Natural'Image (R.Status))
                   & ") from " & URL & "; skipped");
         Result := Failed;
      else
         Put_Line (What & ": failed: " & Books_HTTP.Reason (R) & "; skipped");
         Result := Failed;
      end if;
   end Fetch_One;

   ------------------
   -- Run_Download --
   ------------------

   procedure Run_Download (Self : in out Command; Status : out Exit_Code) is
      From : constant String :=
        (if Flag_Changed (Self, "from") then Flag_String (Self, "from")
         else Default_Save);
      Out_Dir : constant String :=
        (if Flag_Changed (Self, "out") then Flag_String (Self, "out")
         else "downloads");
      Pick : constant Integer :=
        (if Flag_Changed (Self, "pick") then Flag_Integer (Self, "pick") else 1);
      Want_Cover : constant Boolean := Flag_Bool (Self, "cover");
      Want_Text  : constant Boolean := Flag_Bool (Self, "text");
      Both       : constant Boolean := not Want_Cover and then not Want_Text;
      Force      : constant Boolean := Flag_Bool (Self, "force");
      Ok         : Boolean;
   begin
      if From = "" then
         Fail ("--from needs a file name", Status);
         return;
      end if;

      if not Ada.Directories.Exists (From) then
         Fail ("saved search " & From & " not found; run books search first",
               Status);
         return;
      end if;

      declare
         Content : constant String := Read_File (From, Ok);
      begin
         if not Ok then
            Fail ("cannot read saved search " & From
                  & "; run books search first", Status);
            return;
         end if;

         declare
            R : constant Read_Result := Read (Content);
         begin
            if not R.Success
              or else R.Value.Kind /= JSON_Object_Type
              or else not R.Value.Has_Field ("books_saved_search")
              or else not R.Value.Has_Field ("response")
              or else R.Value.Get ("response").Kind /= JSON_Object_Type
            then
               Fail (From & " is not a saved search; run books search first",
                     Status);
               return;
            end if;

            declare
               Response : constant String :=
                 Write (R.Value.Get ("response"), Compact => True);
               Books : Book_List;
               Err   : Unbounded_String;
            begin
               Parse_Docs (Response, Books, Ok, Err);
               if not Ok then
                  Fail (From & " is not a saved search (" & To_String (Err)
                        & "); run books search first", Status);
                  return;
               end if;

               if Pick < 1 or else Pick > Integer (Books.Length) then
                  Fail ("--pick" & Integer'Image (Pick)
                        & " is out of range; the saved search has"
                        & Natural'Image (Natural (Books.Length))
                        & " result(s)", Status);
                  return;
               end if;

               declare
                  B : constant Book := Books.Element (Positive (Pick));
                  Prefix : constant String :=
                    Ada.Directories.Compose
                      (Out_Dir,
                       Trim (Integer'Image (Pick)) & "-"
                       & Slug (To_String (B.Title)));
                  Problems : Natural := 0;
                  Got      : Natural := 0;
                  Res      : Outcome;
               begin
                  Put_Line ("Result" & Integer'Image (Pick) & ": "
                            & To_String (B.Title));

                  if not Ada.Directories.Exists (Out_Dir) then
                     begin
                        Ada.Directories.Create_Path (Out_Dir);
                     exception
                        when E : others =>
                           Fail ("cannot create " & Out_Dir & ": "
                                 & Ada.Exceptions.Exception_Message (E),
                                 Status);
                           return;
                     end;
                  end if;

                  if Want_Cover or else Both then
                     if B.Cover_Id > 0 then
                        Fetch_One
                          (Books_HTTP.Base
                             ("BOOKS_COVERS_URL", "https://covers.openlibrary.org")
                           & "/b/id/"
                           & Trim (Long_Long_Integer'Image (B.Cover_Id))
                           & "-L.jpg",
                           Prefix & "-cover.jpg", Force, "cover", Res);
                        if Res = Saved then
                           Got := Got + 1;
                        elsif Res = Failed then
                           Problems := Problems + 1;
                        end if;
                     else
                        Put_Line ("cover: none available for this result");
                     end if;
                  end if;

                  if Want_Text or else Both then
                     if Length (B.Gutenberg) > 0
                       and then Safe_Id (To_String (B.Gutenberg))
                     then
                        Fetch_One
                          (Books_HTTP.Base
                             ("BOOKS_GUTENBERG_URL", "https://www.gutenberg.org")
                           & "/ebooks/" & To_String (B.Gutenberg)
                           & ".txt.utf-8",
                           Prefix & ".txt", Force, "text", Res);
                     elsif Length (B.IA) > 0
                       and then Safe_Id (To_String (B.IA))
                     then
                        declare
                           Id : constant String := To_String (B.IA);
                        begin
                           Fetch_One
                             (Books_HTTP.Base
                                ("BOOKS_ARCHIVE_URL", "https://archive.org")
                              & "/download/" & Id & "/" & Id & "_djvu.txt",
                              Prefix & ".txt", Force, "text", Res);
                        end;
                     else
                        Put_Line ("text: none available for this result");
                        Res := Skipped;
                     end if;
                     if Res = Saved then
                        Got := Got + 1;
                     elsif Res = Failed then
                        Problems := Problems + 1;
                     end if;
                  end if;

                  Status := (if Problems > 0 and then Got = 0
                             then Failure else Success);
               end;
            end;
         end;
      end;
   end Run_Download;

end Books_Download;
