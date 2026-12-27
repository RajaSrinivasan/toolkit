with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

--  The template catalog, cloner.toml, read from the directory that holds
--  the cloner binary.

package Cloner_Config is

   type Template_Entry is record
      Name       : Unbounded_String;
      Repo       : Unbounded_String;
      Path       : Unbounded_String;  --  "" when the whole repo is the template
      Is_Default : Boolean := False;
   end record;

   package Entry_Vectors is new Ada.Containers.Indefinite_Vectors
     (Positive, Template_Entry);
   subtype Entry_List is Entry_Vectors.Vector;

   type Catalog is record
      Entries     : Entry_List;
      Default     : Natural := 0;  --  index of the default, 0 when none
      File        : Unbounded_String;
   end record;

   function Config_Path return String;
   --  cloner.toml beside the cloner binary.

   function Load return Catalog;
   --  Read and check cloner.toml. Cloner_Error when it is missing or invalid,
   --  including more than one default.

   function Find (C : Catalog; Name : String) return Natural;
   --  Index of the template named Name, or 0.

end Cloner_Config;
