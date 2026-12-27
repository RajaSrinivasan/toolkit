with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Command_Line;
with Ada.Strings.Fixed;

with GNAT.OS_Lib;


package body Cloner_Util is

   use Ada.Strings.Unbounded;

   function Trim (S : String) return String is
     (Ada.Strings.Fixed.Trim (S, Ada.Strings.Both));

   function Join (Dir, Rel : String) return String is
   begin
      if Rel = "" or else Rel = "." then
         return Dir;
      end if;
      if Dir = "" then
         return Rel;
      elsif Dir (Dir'Last) = '/' then
         return Dir & Rel;
      end if;
      return Dir & "/" & Rel;
   end Join;

   function Read_File (Path : String) return String is
      use Ada.Streams;
      File : Stream_IO.File_Type;
   begin
      Stream_IO.Open (File, Stream_IO.In_File, Path);
      declare
         Size : constant Stream_IO.Count := Stream_IO.Size (File);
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
            return S;
         end;
      end;
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise Cloner_Error with "cannot read " & Path;
   end Read_File;

   procedure Write_File (Path : String; Content : String) is
      use Ada.Streams;
      File : Stream_IO.File_Type;
      Dir  : constant String := Ada.Directories.Containing_Directory (Path);
   begin
      if Dir /= "" and then not Ada.Directories.Exists (Dir) then
         Ada.Directories.Create_Path (Dir);
      end if;
      Stream_IO.Create (File, Stream_IO.Out_File, Path);
      declare
         Data : Stream_Element_Array
           (1 .. Stream_Element_Offset (Content'Length));
      begin
         for I in Content'Range loop
            Data (Stream_Element_Offset (I - Content'First + 1)) :=
              Stream_Element (Character'Pos (Content (I)));
         end loop;
         Stream_IO.Write (File, Data);
      end;
      Stream_IO.Close (File);
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise Cloner_Error with "cannot write " & Path;
   end Write_File;

   function Is_Binary (Content : String) return Boolean is
      Last : constant Natural :=
        Natural'Min (Content'Length, 8192);
   begin
      for I in 0 .. Last - 1 loop
         if Content (Content'First + I) = ASCII.NUL then
            return True;
         end if;
      end loop;
      return False;
   end Is_Binary;

   function SHA256 (Path : String) return String is
      Args : Path_List;
      R    : Run_Result;
   begin
      Args.Append ("--");
      Args.Append (Path);
      R := Run ("sha256sum", Args);
      if R.Status /= 0 or else Length (R.Output) < 64 then
         raise Cloner_Error with "sha256sum failed for " & Path;
      end if;
      declare
         S : constant String := To_String (R.Output);
      begin
         return S (S'First .. S'First + 63);
      end;
   end SHA256;

   function Run
     (Program : String;
      Args    : Path_List;
      Input   : String := "";
      Dir     : String := "") return Run_Result
   is
      package OS renames GNAT.OS_Lib;
      Result   : Run_Result;
      Work     : constant String := Temp_Dir;
      In_Path  : constant String := Join (Work, "stdin");
      Out_Path : constant String := Join (Work, "stdout");
      Script   : constant String :=
        "in=$1; out=$2; shift 2; exec ""$@"" < ""$in"" > ""$out""";
      Cwd      : constant String := Ada.Directories.Current_Directory;
   begin
      Write_File (In_Path, Input);
      declare
         Cmd : OS.Argument_List (1 .. Natural (Args.Length) + 6);
      begin
         Cmd (1) := new String'("-c");
         Cmd (2) := new String'(Script);
         Cmd (3) := new String'("sh");
         Cmd (4) := new String'(In_Path);
         Cmd (5) := new String'(Out_Path);
         Cmd (6) := new String'(Program);
         for I in 1 .. Natural (Args.Length) loop
            Cmd (6 + I) := new String'(Args.Element (I));
         end loop;
         if Dir /= "" then
            Ada.Directories.Set_Directory (Dir);
         end if;
         Result.Status := OS.Spawn ("/bin/sh", Cmd);
         if Dir /= "" then
            Ada.Directories.Set_Directory (Cwd);
         end if;
         for A of Cmd loop
            OS.Free (A);
         end loop;
      end;
      if Ada.Directories.Exists (Out_Path) then
         Result.Output := To_Unbounded_String (Read_File (Out_Path));
      end if;
      Ada.Directories.Delete_Tree (Work);
      return Result;
   end Run;

   function Executable_Dir return String is
      package OS renames GNAT.OS_Lib;
      Name : constant String := Ada.Command_Line.Command_Name;
   begin
      if Ada.Directories.Exists (Name)
        and then Ada.Directories.Containing_Directory (Name) /= ""
        and then (for some C of Name => C = '/')
      then
         return Ada.Directories.Containing_Directory
           (Ada.Directories.Full_Name (Name));
      end if;
      declare
         P : OS.String_Access := OS.Locate_Exec_On_Path (Name);
      begin
         if OS."=" (P, null) then
            return Ada.Directories.Current_Directory;
         end if;
         declare
            Full : constant String := Ada.Directories.Full_Name (P.all);
         begin
            OS.Free (P);
            return Ada.Directories.Containing_Directory (Full);
         end;
      end;
   end Executable_Dir;

   Counter : Natural := 0;

   function Temp_Dir return String is
      Base : constant String :=
        (if Ada.Environment_Variables.Exists ("TMPDIR")
         then Ada.Environment_Variables.Value ("TMPDIR") else "/tmp");
   begin
      for Attempt in 1 .. 1000 loop
         Counter := Counter + 1;
         declare
            D : constant String := Join
              (Base, "cloner-" & Trim (Integer'Image (Counter)) & "-"
               & Trim (Integer'Image (Counter)));
         begin
            if not Ada.Directories.Exists (D) then
               Ada.Directories.Create_Path (D);
               return D;
            end if;
         end;
      end loop;
      raise Cloner_Error with "cannot create a temporary directory";
   end Temp_Dir;

end Cloner_Util;
