with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

--  Small helpers shared by the cloner packages: files, running programs,
--  SHA-256, and a list of relative paths.

package Cloner_Util is

   Cloner_Error : exception;
   --  Raised with a user-facing message. The command handler prints it and
   --  exits with status 1.

   package Path_Vectors is new Ada.Containers.Indefinite_Vectors
     (Positive, String);
   subtype Path_List is Path_Vectors.Vector;

   function Read_File (Path : String) return String;
   --  Whole file as bytes. Cloner_Error when it cannot be read.

   procedure Write_File (Path : String; Content : String);
   --  Write bytes, creating parent directories. Cloner_Error on failure.

   function Is_Binary (Content : String) return Boolean;
   --  True when the first 8 KiB contain a NUL byte.

   function SHA256 (Path : String) return String;
   --  Hex SHA-256 of a file, from the sha256sum program.

   type Run_Result is record
      Status : Integer := 0;
      Output : Unbounded_String;
   end record;

   function Run
     (Program : String;
      Args    : Path_List;
      Input   : String := "";
      Dir     : String := "") return Run_Result;
   --  Run Program with Args and Input on standard input. Dir, when not
   --  empty, is the working directory. Output holds standard output;
   --  standard error passes through. Status is 0 on success, non-zero
   --  otherwise.

   function Executable_Dir return String;
   --  Directory that holds the running cloner binary.

   function Temp_Dir return String;
   --  A new empty temporary directory.

   function Trim (S : String) return String;

   function Join (Dir, Rel : String) return String;

end Cloner_Util;
