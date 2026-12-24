with Ada.Command_Line;
with Ada.Environment_Variables;

with cmdtree;          use cmdtree;
with cmdtree.commands; use cmdtree.commands;
with cmdtree.flags;    use cmdtree.flags;

with cmdtree_Test_Handlers; use cmdtree_Test_Handlers;

--  Test program for the cmdtree library. It builds one small command tree
--  and runs it on the process arguments. Each handler prints what it saw,
--  so tests/run.sh can check stdout, stderr, and the exit status.
--
--  Setting CMDTREE_TEST_NO_VERSION makes the root have no version, to check
--  that --version is then an unknown flag.
--
--  demo [--verbose|-v] [--color C] [--version] [COMMAND]
--    hello [NAME] [--shout|-s] [--greeting|-g G]     0 or 1 argument
--    repeat TEXT [--times|-n N] [--macro|-m M]...    exactly 1 argument
--    count ARG ARG [ARG]                            2 or 3 arguments
--    fail                                           handler returns Failure
--    group                                          subcommands, no handler
--      leaf

procedure cmdtree_Tests is

   Root   : constant Command_Access :=
     Create ("demo", "Demo command tree for cmdtree tests",
             Run_Root'Access);
   Hello  : constant Command_Access :=
     Create ("hello", "Say hello", Run_Hello'Access);
   Repeat : constant Command_Access :=
     Create ("repeat", "Repeat a text", Run_Repeat'Access);
   Count  : constant Command_Access :=
     Create ("count", "Count its arguments", Run_Count'Access);
   Fail   : constant Command_Access :=
     Create ("fail", "Report a runtime error", Run_Fail'Access);
   Group  : constant Command_Access :=
     Create ("group", "A command with subcommands and no handler");
   Leaf   : constant Command_Access :=
     Create ("leaf", "A subcommand of group", Run_Count'Access);

begin
   if not Ada.Environment_Variables.Exists ("CMDTREE_TEST_NO_VERSION") then
      Set_Version (Root, "1.2.3");
   end if;
   Set_Long (Root, "demo exercises the cmdtree library.");

   Add_Flag_Bool (Root, "verbose", "v", Persistent => True,
                  Help => "Verbose output");
   Add_Flag_String (Root, "color", Default => "auto",
                    Help => "Color output: auto, always, never");

   Add_Command (Root, Hello);
   Add_Flag_Bool (Hello, "shout", "s", Help => "Print in capitals");
   Add_Flag_String (Hello, "greeting", "g", Default => "Hello",
                    Help => "Greeting to use");
   Require_Args (Hello, 0, 1);
   Set_Use (Hello, "[NAME]");

   Add_Command (Root, Repeat);
   Add_Flag_Integer (Repeat, "times", "n", Default => 1,
                     Help => "How many times");
   Add_Flag_Strings (Repeat, "macro", "m", Help => "Define a macro");
   Require_Args (Repeat, 1, 1);
   Set_Use (Repeat, "TEXT");

   Add_Command (Root, Count);
   Require_Args (Count, 2, 3);

   Add_Command (Root, Fail);

   Add_Command (Root, Group);
   Add_Command (Group, Leaf);

   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Execute (Root)));
end cmdtree_Tests;
