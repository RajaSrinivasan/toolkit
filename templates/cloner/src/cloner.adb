--$= rename(f"{name}.adb")
with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;

with cmdtree;          use cmdtree;
with cmdtree.commands; use cmdtree.commands;

with Cloner_Commands; use Cloner_Commands;   --$ line.replace("Cloner", name.capitalize())

--$> print("--  generated for " + name + " from template " + template + " in " + year)
--$
procedure Cloner is   --$ line.replace("Cloner", name.capitalize())
   Root : constant Command_Access :=
     Create ("cloner", "Stub command");   --$ line.replace("cloner", name)
   Hello : constant Command_Access :=
     Create ("hello", "Say hello (stub)", Run_Hello'Access);
begin
   Set_Version (Root, "0.1.0");
   Add_Command (Root, Hello);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Execute (Root)));
end Cloner;   --$ line.replace("Cloner", name.capitalize())
