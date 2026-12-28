--$= rename(f"{name}_commands.ads")
with cmdtree; use cmdtree;

package Cloner_Commands is   --$ line.replace("Cloner", name.capitalize())
   procedure Run_Hello (Self : in out Command; Status : out Exit_Code);
end Cloner_Commands;   --$ line.replace("Cloner", name.capitalize())
