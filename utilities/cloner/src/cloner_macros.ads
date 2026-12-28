with Ada.Containers.Indefinite_Vectors;

--  Macros: built-in name, template, and year, plus --macro NAME=VALUE.

package Cloner_Macros is

   type Macro is record
      Name  : String (1 .. 64);
      N_Len : Natural := 0;
      Value : String (1 .. 4096);
      V_Len : Natural := 0;
   end record;

   package Macro_Vectors is new Ada.Containers.Indefinite_Vectors
     (Positive, Macro);
   subtype Macro_List is Macro_Vectors.Vector;

   procedure Set (List : in out Macro_List; Name : String; Value : String);
   --  Add or replace. Cloner_Error when Name is not a Python identifier or
   --  is a reserved driver name.

   function Has (List : Macro_List; Name : String) return Boolean;
   function Value (List : Macro_List; Name : String) return String;

   procedure Add_Argument (List : in out Macro_List; Arg : String);
   --  Parse NAME=VALUE from --macro.

end Cloner_Macros;
