--$= rename(f"{name}_commands.adb")
with Ada.Text_IO; use Ada.Text_IO;

package body Cloner_Commands is   --$ line.replace("Cloner", name.capitalize())

   procedure Run_Hello (Self : in out Command; Status : out Exit_Code) is
      pragma Unreferenced (Self);
   begin
      Put_Line ("hello from cloner");   --$ line.replace("cloner", name)
      Status := Success;
   end Run_Hello;

end Cloner_Commands;   --$ line.replace("Cloner", name.capitalize())
