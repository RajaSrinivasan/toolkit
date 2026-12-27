with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

with Cloner_Config; use Cloner_Config;
with Cloner_Macros; use Cloner_Macros;
with Cloner_Util;   use Cloner_Util;

--  Fetching templates, rendering them, and the create and update commands.

package Cloner_Generate is

   type Rendered_File is record
      Path    : Unbounded_String;  --  path in the generated project
      Content : Unbounded_String;
   end record;

   package Rendered_Vectors is new Ada.Containers.Indefinite_Vectors
     (Positive, Rendered_File);
   subtype Rendered_List is Rendered_Vectors.Vector;

   type Rendered_Tree is record
      Files : Rendered_List;
      Dirs  : Path_List;  --  directories, including empty ones
      Commit : Unbounded_String;
   end record;

   procedure Fetch (E : Template_Entry; Tree : out Rendered_Tree;
                    Macros : Macro_List; Keep : Boolean);
   --  Copy the template to a temporary place, render it, and fill Tree.

   procedure Create
     (Name     : String;
      Dest     : String;
      Template : String;  --  "" for the default
      Macros   : Macro_List;
      Keep     : Boolean);

   procedure Update
     (Project  : String;
      Template : String;  --  "" for the template in the stamp
      New_Files : Boolean;
      Replace  : Boolean;
      Force    : Boolean;
      Macros   : Macro_List;
      Keep     : Boolean);

end Cloner_Generate;
