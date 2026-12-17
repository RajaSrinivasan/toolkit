with Ada.Strings.Unbounded;
with GNAT.Strings;

package impl is
   verbose : Boolean := True;

   -- gnatformat was requested and could not be run, or it rejected a source.
   -- codemd writes the reason to standard error and stops.
   Format_Error : exception;

   function Is_Ada_Source (Filename : String) return Boolean;

   -- Copy an Ada source to a temporary directory, run
   -- `gnatformat --no-project` on that copy, and return the copy's path.
   -- The caller's file is not opened for writing. Release_Formatted_Copy
   -- deletes the temporary directory. Raises Format_Error when gnatformat
   -- is not on PATH or returns a non-zero status.
   procedure Format_Ada_Copy
     (Filename : String;
      Path     : out Ada.Strings.Unbounded.Unbounded_String;
      Temp_Dir : out Ada.Strings.Unbounded.Unbounded_String);

   procedure Release_Formatted_Copy
     (Temp_Dir : Ada.Strings.Unbounded.Unbounded_String);

   procedure Extract
     (inputfilename : String;
      segment       : String := "*";
      caption       : GNAT.Strings.String_Access := null;
      content_path  : String := "");

   procedure Extract
     (inputfilename : String;
      lineno_from   : Integer;
      linecount     : Integer;
      caption       : GNAT.Strings.String_Access := null;
      content_path  : String := "");

   procedure Execute
     (command : String; lineno_from : Integer := 0; linecount : Integer := 0);

end impl;
