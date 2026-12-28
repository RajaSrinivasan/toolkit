with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Vectors;
with Ada.Directories;
with Ada.Strings.Fixed;

with Cloner_Driver;
with Cloner_Util; use Cloner_Util;

package body Cloner_Directives is

   function Lower (S : String) return String is
     (Ada.Characters.Handling.To_Lower (S));

   function Extension (Name : String) return String is
   begin
      for I in reverse Name'Range loop
         if Name (I) = '.' then
            return Lower (Name (I .. Name'Last));
         end if;
         if Name (I) = '/' then
            exit;
         end if;
      end loop;
      return "";
   end Extension;

   function Marker (Rel_Path : String) return String is
      Ext : constant String := Extension (Ada.Directories.Simple_Name (Rel_Path));
   begin
      if Ext = ".ads" or else Ext = ".adb" or else Ext = ".gpr" then
         return "--";
      elsif Ext = ".c" or else Ext = ".h" or else Ext = ".cxx"
        or else Ext = ".cpp" or else Ext = ".c++"
      then
         return "//";
      end if;
      return "#";
   end Marker;

   type Kind is (Plain, Line_Case, Alone, File_Case, Insert_Case);

   type Piece is record
      K         : Kind := Plain;
      Code      : Unbounded_String;
      Text      : Unbounded_String;  --  line without the directive
      Directive : Unbounded_String;  --  directive from the marker to the end
   end record;

   package Piece_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Piece);

   function Find_Directive (L : String; M : String) return Natural is
      --  Index of the marker that starts a directive, or 0.
   begin
      if L'Length < M'Length + 1 then
         return 0;
      end if;
      for I in L'First .. L'Last - M'Length loop
         if L (I .. I + M'Length - 1) = M
           and then L (I + M'Length) = '$'
         then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Directive;

   function Blank (S : String) return Boolean is
   begin
      for C of S loop
         if C /= ' ' and then C /= ASCII.HT then
            return False;
         end if;
      end loop;
      return True;
   end Blank;

   function Has_Directive (Rel_Path : String; Content : String) return Boolean is
      M : constant String := Marker (Rel_Path);
   begin
      return Find_Directive (Content, M) /= 0;
   end Has_Directive;

   procedure Split_Lines
     (Content   : String;
      Lines     : out Piece_Vectors.Vector;
      Ends_NL   : out Boolean)
   is
      Start : Integer := Content'First;
   begin
      Lines.Clear;
      Ends_NL := Content'Length > 0 and then Content (Content'Last) = ASCII.LF;
      if Content'Length = 0 then
         return;
      end if;
      for I in Content'Range loop
         if Content (I) = ASCII.LF then
            declare
               Last : Integer := I - 1;
               P    : Piece;
            begin
               if Last >= Start and then Content (Last) = ASCII.CR then
                  Last := Last - 1;
               end if;
               if Last >= Start then
                  P.Text := To_Unbounded_String (Content (Start .. Last));
               end if;
               Lines.Append (P);
            end;
            Start := I + 1;
         end if;
      end loop;
      if Start <= Content'Last then
         declare
            P : Piece;
         begin
            P.Text := To_Unbounded_String (Content (Start .. Content'Last));
            Lines.Append (P);
         end;
      end if;
   end Split_Lines;

   procedure Classify
     (Rel_Path : String;
      Lines    : in out Piece_Vectors.Vector)
   is
      M : constant String := Marker (Rel_Path);
   begin
      for I in 1 .. Natural (Lines.Length) loop
         declare
            P   : Piece := Lines.Element (I);
            L   : constant String := To_String (P.Text);
            Pos : constant Natural := Find_Directive (L, M);
         begin
            if Pos /= 0 then
               declare
                  After : constant Natural := Pos + M'Length + 1;  -- after $
                  Tag_At : constant Natural := After;
               begin
                  P.Directive := To_Unbounded_String (L (Pos .. L'Last));
                  P.Text := To_Unbounded_String (L (L'First .. Pos - 1));
                  if After > L'Last then
                     P.K := (if Blank (L (L'First .. Pos - 1)) then Alone else Line_Case);
                     P.Code := Null_Unbounded_String;
                  else
                     declare
                        Tag : constant Character := L (Tag_At);
                        Code_From : Natural := After;
                     begin
                        if Tag = '=' then
                           P.K := File_Case;
                           Code_From := After + 1;
                        elsif Tag = '>' then
                           P.K := Insert_Case;
                           Code_From := After + 1;
                        elsif Tag = ' ' or else Tag = ASCII.HT
                          or else Ada.Characters.Handling.Is_Letter (Tag)
                          or else Tag in '_' | '(' | '"' | ''' | '[' | '{'
                            or else Ada.Characters.Handling.Is_Digit (Tag)
                        then
                           P.K := Line_Case;
                        else
                           raise Cloner_Error with Rel_Path & ":"
                             & Trim (Integer'Image (I))
                             & ": unknown directive tag '" & Tag & "'";
                        end if;
                        while Code_From <= L'Last
                          and then L (Code_From) in ' ' | ASCII.HT
                        loop
                           Code_From := Code_From + 1;
                        end loop;
                        if Code_From <= L'Last then
                           P.Code := To_Unbounded_String (L (Code_From .. L'Last));
                        end if;
                        if P.K = Line_Case
                          and then Blank (L (L'First .. Pos - 1))
                        then
                           P.K := Alone;
                        end if;
                        if P.K in File_Case | Insert_Case
                          and then not Blank (L (L'First .. Pos - 1))
                        then
                           raise Cloner_Error with Rel_Path & ":"
                             & Trim (Integer'Image (I))
                             & ": a file or insert directive must be the only"
                             & " thing on its line";
                        end if;
                     end;
                  end if;
                  --  A bare "--$" alone is Alone; a bare "--$" after code is a
                  --  line directive with empty code, which returns nothing.
                  Lines.Replace_Element (I, P);
               end;
            end if;
         end;
      end loop;
   end Classify;

   function Kind_Char (K : Kind) return Character is
     (case K is
         when Plain => 'P',
         when Line_Case => 'L',
         when Alone => 'A',
         when File_Case => 'F',
         when Insert_Case => 'I');

   function Len (S : String) return String is
     (Trim (Integer'Image (S'Length)));

   procedure Process
     (Rel_Path : String;
      Content  : String;
      Macros   : Macro_List;
      Keep     : Boolean;
      Result   : out File_Result)
   is
      Lines   : Piece_Vectors.Vector;
      Ends_NL : Boolean;
      Any     : Boolean := False;
   begin
      Result := (Null_Unbounded_String, Null_Unbounded_String, False);
      Split_Lines (Content, Lines, Ends_NL);
      Classify (Rel_Path, Lines);
      for I in 1 .. Natural (Lines.Length) loop
         if Lines.Element (I).K /= Plain then
            Any := True;
         end if;
      end loop;

      if not Any then
         Result.Content := To_Unbounded_String (Content);
         return;
      end if;

      declare
         Work   : constant String := Temp_Dir;
         Driver : constant String := Join (Work, "driver.py");
         Input  : Unbounded_String;
      begin
         Write_File (Driver, Cloner_Driver.Source);
         Append (Input, "KEEP " & (if Keep then "1" else "0") & ASCII.LF);
         Append (Input, "FILENAME " & Len (Rel_Path) & ASCII.LF & Rel_Path);
         Append (Input, "MACROS " & Trim (Natural'Image (Natural (Macros.Length)))
                 & ASCII.LF);
         for I in 1 .. Natural (Macros.Length) loop
            declare
               M : constant Macro := Macros.Element (I);
               V : constant String := M.Value (1 .. M.V_Len);
            begin
               Append (Input, M.Name (1 .. M.N_Len) & " " & Len (V) & ASCII.LF & V);
            end;
         end loop;
         Append (Input, "LINES " & Trim (Natural'Image (Natural (Lines.Length)))
                 & ASCII.LF);
         for I in 1 .. Natural (Lines.Length) loop
            declare
               P : constant Piece := Lines.Element (I);
               C : constant String := To_String (P.Code);
               T : constant String := To_String (P.Text);
               D : constant String := To_String (P.Directive);
            begin
               Append (Input, Kind_Char (P.K) & " " & Len (C) & " " & Len (T)
                       & " " & Len (D) & ASCII.LF & C & T & D);
            end;
         end loop;

         declare
            Args : Path_List;
            R    : Run_Result;
         begin
            Args.Append (Driver);
            R := Run ("python3", Args, To_String (Input));
            Ada.Directories.Delete_Tree (Work);
            if R.Status /= 0 then
               raise Cloner_Error with Rel_Path & ": python3 failed";
            end if;
            declare
               O : constant String := To_String (R.Output);
            begin
               if O'Length >= 6 and then O (O'First .. O'First + 5) = "ERROR " then
                  declare
                     Rest : constant String := O (O'First + 6 .. O'Last);
                     Sp : Natural := 0;
                  begin
                     for I in Rest'Range loop
                        if Rest (I) = ' ' then
                           Sp := I;
                           exit;
                        end if;
                     end loop;
                     raise Cloner_Error with Rel_Path & ":" & Rest (Rest'First .. Sp - 1)
                       & ": " & Trim (Rest (Sp + 1 .. Rest'Last));
                  end;
               end if;
               if O'Length < 3 or else O (O'First .. O'First + 2) /= "OK " then
                  raise Cloner_Error with Rel_Path & ": unexpected driver output";
               end if;

               --  Parse OK line.
               declare
                  Pos : Natural := O'First;

                  procedure Next_Line (S : out Unbounded_String) is
                     Start : constant Natural := Pos;
                  begin
                     while Pos <= O'Last and then O (Pos) /= ASCII.LF loop
                        Pos := Pos + 1;
                     end loop;
                     S := To_Unbounded_String (O (Start .. Pos - 1));
                     if Pos <= O'Last then
                        Pos := Pos + 1;
                     end if;
                  end Next_Line;

                  Header : Unbounded_String;
                  Count_Line : Unbounded_String;
                  N : Natural;
               begin
                  Next_Line (Header);
                  declare
                     H : constant String := To_String (Header);
                     --  "OK <rename len> <remove>"
                     A : Natural := H'First + 3;
                     B : Natural;
                  begin
                     B := A;
                     while B <= H'Last and then H (B) /= ' ' loop
                        B := B + 1;
                     end loop;
                     declare
                        RL : constant Integer := Integer'Value (H (A .. B - 1));
                        RM : constant Integer := Integer'Value (H (B + 1 .. H'Last));
                     begin
                        Result.Remove := RM = 1;
                        if RL >= 0 then
                           Result.Rename := To_Unbounded_String (O (Pos .. Pos + RL - 1));
                           Pos := Pos + RL;
                        end if;
                     end;
                  end;

                  Next_Line (Count_Line);
                  declare
                     CL : constant String := To_String (Count_Line);
                  begin
                     N := Natural'Value (CL (CL'First + 6 .. CL'Last));
                  end;
                  for I in 1 .. N loop
                     declare
                        LL : Unbounded_String;
                        L  : Natural;
                     begin
                        Next_Line (LL);
                        L := Natural'Value (To_String (LL));
                        Append (Result.Content, O (Pos .. Pos + L - 1));
                        Pos := Pos + L;
                        if I < N or else Ends_NL then
                           Append (Result.Content, ASCII.LF);
                        end if;
                     end;
                  end loop;
               end;
            end;
         end;
      end;
   end Process;

end Cloner_Directives;
