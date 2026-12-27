
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;

with GNATCOLL.JSON; use GNATCOLL.JSON;

with Util.Encoders.URI;

with cmdtree.flags; use cmdtree.flags;

with Books_HTTP;

package body Books_Search is

   function Trim (S : String) return String is
     (Ada.Strings.Fixed.Trim (S, Ada.Strings.Both));

   function Image (N : Long_Long_Integer) return String is
     (Trim (Long_Long_Integer'Image (N)));

   function Field_String (Obj : JSON_Value; Name : String) return String is
   begin
      if Obj.Kind = JSON_Object_Type and then Obj.Has_Field (Name) then
         declare
            V : constant JSON_Value := Obj.Get (Name);
         begin
            case V.Kind is
               when JSON_String_Type =>
                  return V.Get;
               when JSON_Int_Type =>
                  return Image (Long_Long_Integer'(V.Get));
               when others =>
                  return "";
            end case;
         end;
      end if;
      return "";
   end Field_String;

   function First_Of (Obj : JSON_Value; Name : String) return String is
      --  First element of an array field, or the field itself when scalar.
   begin
      if Obj.Kind = JSON_Object_Type and then Obj.Has_Field (Name) then
         declare
            V : constant JSON_Value := Obj.Get (Name);
         begin
            if V.Kind = JSON_Array_Type then
               declare
                  A : constant JSON_Array := V.Get;
               begin
                  if Length (A) > 0 then
                     declare
                        E : constant JSON_Value := Get (A, 1);
                     begin
                        if E.Kind = JSON_String_Type then
                           return E.Get;
                        elsif E.Kind = JSON_Int_Type then
                           return Image (Long_Long_Integer'(E.Get));
                        end if;
                     end;
                  end if;
                  return "";
               end;
            elsif V.Kind = JSON_String_Type then
               return V.Get;
            elsif V.Kind = JSON_Int_Type then
               return Image (Long_Long_Integer'(V.Get));
            end if;
         end;
      end if;
      return "";
   end First_Of;

   function Join_Authors (Obj : JSON_Value) return String is
      Result : Unbounded_String;
   begin
      if Obj.Kind = JSON_Object_Type and then Obj.Has_Field ("author_name") then
         declare
            V : constant JSON_Value := Obj.Get ("author_name");
         begin
            if V.Kind = JSON_Array_Type then
               declare
                  A : constant JSON_Array := V.Get;
               begin
                  for I in 1 .. Length (A) loop
                     declare
                        E : constant JSON_Value := Get (A, I);
                     begin
                        if E.Kind = JSON_String_Type then
                           if Length (Result) > 0 then
                              Append (Result, ", ");
                           end if;
                           Append (Result, String'(E.Get));
                        end if;
                     end;
                  end loop;
               end;
            elsif V.Kind = JSON_String_Type then
               Result := To_Unbounded_String (String'(V.Get));
            end if;
         end;
      end if;
      return To_String (Result);
   end Join_Authors;

   ----------------
   -- Parse_Docs --
   ----------------

   procedure Parse_Docs
     (Response : String;
      Books    : out Book_List;
      Ok       : out Boolean;
      Error    : out Unbounded_String)
   is
      R : constant Read_Result := Read (Response);
   begin
      Books.Clear;
      Error := Null_Unbounded_String;
      if not R.Success then
         Ok := False;
         Error := To_Unbounded_String
           ("not valid JSON: " & To_String (R.Error.Message));
         return;
      end if;
      if R.Value.Kind /= JSON_Object_Type
        or else not R.Value.Has_Field ("docs")
        or else R.Value.Get ("docs").Kind /= JSON_Array_Type
      then
         Ok := False;
         Error := To_Unbounded_String ("no docs array in the response");
         return;
      end if;

      declare
         Docs : constant JSON_Array := R.Value.Get ("docs");
      begin
         for I in 1 .. Length (Docs) loop
            declare
               D : constant JSON_Value := Get (Docs, I);
               B : Book;
            begin
               if D.Kind = JSON_Object_Type then
                  B.Title := To_Unbounded_String (Field_String (D, "title"));
                  B.Authors := To_Unbounded_String (Join_Authors (D));
                  B.Year := To_Unbounded_String
                    (Field_String (D, "first_publish_year"));
                  B.Key := To_Unbounded_String (Field_String (D, "key"));
                  if D.Has_Field ("cover_i")
                    and then D.Get ("cover_i").Kind = JSON_Int_Type
                  then
                     B.Cover_Id := Long_Long_Integer'(JSON_Value'(D.Get ("cover_i")).Get);
                     if B.Cover_Id < 0 then
                        B.Cover_Id := 0;
                     end if;
                  end if;
                  B.Gutenberg := To_Unbounded_String
                    (First_Of (D, "id_project_gutenberg"));
                  B.IA := To_Unbounded_String (First_Of (D, "ia"));
                  if D.Has_Field ("has_fulltext")
                    and then D.Get ("has_fulltext").Kind = JSON_Boolean_Type
                  then
                     B.Has_Full := D.Get ("has_fulltext");
                  end if;
               end if;
               Books.Append (B);
            end;
         end loop;
      end;
      Ok := True;
   end Parse_Docs;

   ----------------
   -- Print_List --
   ----------------

   procedure Print_List (Books : Book_List) is
      function Show (S : Unbounded_String; Fallback : String) return String is
        (if Length (S) = 0 then Fallback else To_String (S));
   begin
      for I in 1 .. Natural (Books.Length) loop
         declare
            B : constant Book := Books.Element (I);
            Text : constant String :=
              (if Length (B.Gutenberg) > 0 then
                  "yes (Gutenberg " & To_String (B.Gutenberg) & ")"
               elsif Length (B.IA) > 0 then
                  "yes (Internet Archive " & To_String (B.IA) & ")"
               else "no");
         begin
            Put_Line (Trim (Integer'Image (I)) & ". " & Show (B.Title, "(no title)"));
            Put_Line ("   authors: " & Show (B.Authors, "(unknown)"));
            Put_Line ("   first published: " & Show (B.Year, "(unknown)"));
            Put_Line ("   key: " & Show (B.Key, "(none)"));
            Put_Line ("   cover: " & (if B.Cover_Id > 0 then "yes" else "no"));
            Put_Line ("   text: " & Text);
         end;
      end loop;
   end Print_List;

   function Quoted (S : String) return String is
      V : constant JSON_Value := Create (S);
   begin
      return Write (V);
   end Quoted;

   procedure Write_Saved
     (Path     : String;
      Author   : String;
      Title    : String;
      Limit    : Integer;
      Response : String;
      Ok       : out Boolean;
      Error    : out Unbounded_String)
   is
      File : File_Type;
   begin
      Create (File, Out_File, Path);
      Put_Line (File, "{");
      Put_Line (File, "  ""books_saved_search"": 1,");
      Put_Line (File, "  ""query"": {");
      Put_Line (File, "    ""author"": " & Quoted (Author) & ",");
      Put_Line (File, "    ""title"": " & Quoted (Title) & ",");
      Put_Line (File, "    ""limit"": " & Trim (Integer'Image (Limit)));
      Put_Line (File, "  },");
      Put_Line (File, "  ""response"": ");
      Put (File, Response);
      if Response'Length = 0 or else Response (Response'Last) /= ASCII.LF then
         New_Line (File);
      end if;
      Put_Line (File, "}");
      Close (File);
      Ok := True;
      Error := Null_Unbounded_String;
   exception
      when E : others =>
         if Is_Open (File) then
            Close (File);
         end if;
         Ok := False;
         Error := To_Unbounded_String (Ada.Exceptions.Exception_Message (E));
   end Write_Saved;

   ----------------
   -- Run_Search --
   ----------------

   procedure Run_Search (Self : in out Command; Status : out Exit_Code) is
      Author : constant String := Flag_String (Self, "author");
      Title  : constant String := Flag_String (Self, "title");
      Limit  : constant Integer := Flag_Integer (Self, "limit");
      Save   : constant String :=
        (if Flag_Changed (Self, "save-json")
         then Flag_String (Self, "save-json")
         else Default_Save);
   begin
      if Author = "" and then Title = "" then
         Put_Line (Standard_Error,
                   "Error: books search needs --author NAME or --title TITLE");
         Status := Usage;
         return;
      end if;
      if Limit < 1 then
         Put_Line (Standard_Error, "Error: --limit must be at least 1");
         Status := Usage;
         return;
      end if;
      if Save = "" then
         Put_Line (Standard_Error, "Error: --save-json needs a file name");
         Status := Usage;
         return;
      end if;

      declare
         URL : Unbounded_String := To_Unbounded_String
           (Books_HTTP.Base ("BOOKS_OPENLIBRARY_URL", "https://openlibrary.org")
            & "/search.json?");
         Content : Unbounded_String;
         R    : Books_HTTP.Result;
         Books : Book_List;
         Ok   : Boolean;
         Err  : Unbounded_String;
         Sep  : Unbounded_String;
      begin
         if Author /= "" then
            Append (URL, "author=" & Util.Encoders.URI.Encode (Author));
            Sep := To_Unbounded_String ("&");
         end if;
         if Title /= "" then
            Append (URL, To_String (Sep) & "title=" & Util.Encoders.URI.Encode (Title));
            Sep := To_Unbounded_String ("&");
         end if;
         Append (URL, To_String (Sep) & "limit=" & Trim (Integer'Image (Limit)));
         Append (URL,
                 "&fields=key,title,author_name,first_publish_year,"
                 & "cover_i,ia,has_fulltext,id_project_gutenberg");

         Books_HTTP.Get (To_String (URL), Content, R);
         if not R.Ok then
            Put_Line (Standard_Error,
                      "Error: search request failed: " & Books_HTTP.Reason (R));
            Status := Failure;
            return;
         end if;
         if R.Status /= 200 then
            Put_Line (Standard_Error,
                      "Error: search request failed: HTTP"
                      & Trim (Natural'Image (R.Status)));
            Status := Failure;
            return;
         end if;

         Parse_Docs (To_String (Content), Books, Ok, Err);
         if not Ok then
            Put_Line (Standard_Error,
                      "Error: search response " & To_String (Err));
            Status := Failure;
            return;
         end if;

         if Books.Is_Empty then
            Put_Line ("No matches.");
         else
            Print_List (Books);
         end if;

         Write_Saved (Save, Author, Title, Limit, To_String (Content), Ok, Err);
         if not Ok then
            Put_Line (Standard_Error,
                      "Error: cannot save search to " & Save & ": "
                      & To_String (Err));
            Status := Failure;
            return;
         end if;
         Put_Line ("Saved " & Trim (Natural'Image (Natural (Books.Length)))
                   & " result(s) to " & Save);
         Status := Success;
      end;
   end Run_Search;

end Books_Search;
