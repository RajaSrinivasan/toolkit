with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

with Cloner_Macros; use Cloner_Macros;

--  Comment directives in template files: find them by file type, run their
--  Python code through the driver, and build the output text.

package Cloner_Directives is

   function Marker (Rel_Path : String) return String;
   --  Comment marker for the file: "--", "//", or "#".

   function Has_Directive (Rel_Path : String; Content : String) return Boolean;

   type File_Result is record
      Content : Unbounded_String;
      Rename  : Unbounded_String;  --  "" when no rename
      Remove  : Boolean := False;
   end record;

   procedure Process
     (Rel_Path : String;
      Content  : String;
      Macros   : Macro_List;
      Keep     : Boolean;
      Result   : out File_Result);
   --  Apply the directives of one text file. Cloner_Error with file and line
   --  on an unknown tag, a Python error, or a line directive returning None.

end Cloner_Directives;
