with Ada.Command_Line;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;

with cmdtree;          use cmdtree;
with cmdtree.commands; use cmdtree.commands;
with cmdtree.flags;    use cmdtree.flags;

with Cloner_Config;   use Cloner_Config;
with Cloner_Generate; use Cloner_Generate;
with Cloner_Macros;   use Cloner_Macros;
with Cloner_Util;     use Cloner_Util;

--  cloner create NAME [DIRECTORY] [TEMPLATE] [--macro NAME=VALUE]... [--keep-directives]
--  cloner list
--  cloner update PROJECT [TEMPLATE] (--new-files | --replace) [--force]
--                 [--macro NAME=VALUE]... [--keep-directives]

with Cloner_Commands;

procedure Cloner is
   Root : constant Command_Access :=
     Create ("cloner", "Create a new project from a buildable template");
   Create_Cmd : constant Command_Access :=
     Create ("create", "Create a project from a template", Cloner_Commands.Run_Create'Access);
   List_Cmd : constant Command_Access :=
     Create ("list", "List the templates in cloner.toml", Cloner_Commands.Run_List'Access);
   Update_Cmd : constant Command_Access :=
     Create ("update", "Update a generated project from its template",
             Cloner_Commands.Run_Update'Access);

begin
   Set_Version (Root, "0.1.0");
   Set_Long (Root,
             "cloner creates a new project from a template listed in cloner.toml, "
             & "which sits in the same directory as the cloner binary.");

   Add_Command (Root, Create_Cmd);
   Require_Args (Create_Cmd, 1, 3);
   Set_Use (Create_Cmd, "NAME [DIRECTORY] [TEMPLATE]");
   Add_Flag_Strings (Create_Cmd, "macro", Help => "Set a macro, NAME=VALUE");
   Add_Flag_Bool (Create_Cmd, "keep-directives",
                  Help => "Keep template directives in the generated files");

   Add_Command (Root, List_Cmd);
   Require_Args (List_Cmd, 0, 0);

   Add_Command (Root, Update_Cmd);
   Require_Args (Update_Cmd, 1, 2);
   Set_Use (Update_Cmd, "PROJECT [TEMPLATE]");
   Add_Flag_Bool (Update_Cmd, "new-files", Help => "Add files that are missing");
   Add_Flag_Bool (Update_Cmd, "replace",
                  Help => "Replace files the user has not edited");
   Add_Flag_Bool (Update_Cmd, "force",
                  Help => "With --replace, also replace edited files");
   Add_Flag_Strings (Update_Cmd, "macro", Help => "Set a macro, NAME=VALUE");
   Add_Flag_Bool (Update_Cmd, "keep-directives",
                  Help => "Keep template directives in the generated files");

   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Execute (Root)));
end Cloner;
