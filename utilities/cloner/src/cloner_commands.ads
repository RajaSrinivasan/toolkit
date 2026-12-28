with cmdtree; use cmdtree;

package Cloner_Commands is
   procedure Run_Create (Self : in out Command; Status : out Exit_Code);
   procedure Run_List (Self : in out Command; Status : out Exit_Code);
   procedure Run_Update (Self : in out Command; Status : out Exit_Code);
end Cloner_Commands;
