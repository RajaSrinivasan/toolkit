with Ada.Command_Line;

with cmdtree;          use cmdtree;
with cmdtree.commands; use cmdtree.commands;
with cmdtree.flags;    use cmdtree.flags;

with Greeter_Handlers; use Greeter_Handlers;

--  greeter: a small example of the cmdtree library.
--
--  greeter [--verbose|-v] [--version] [COMMAND]
--    hello [NAME...] [--shout|-s] [--greeting|-g TEXT]
--    repeat TEXT [--times|-n N] [--number]

procedure Greeter is

   Root   : constant Command_Access :=
     Create ("greeter", "Greet people from the command line");
   Hello  : constant Command_Access :=
     Create ("hello", "Say hello to each NAME", Run_Hello'Access);
   Repeat : constant Command_Access :=
     Create ("repeat", "Print TEXT several times", Run_Repeat'Access);

begin
   Set_Version (Root, "0.1.0");
   Set_Long (Root,
             "greeter is a small example of the cmdtree command tree library.");

   --  Persistent: accepted by greeter and by both subcommands.
   Add_Flag_Bool (Root, "verbose", "v", Persistent => True,
                  Help => "Print a note about what the command does");

   Add_Command (Root, Hello);
   Add_Flag_Bool (Hello, "shout", "s", Help => "Print in capital letters");
   Add_Flag_String (Hello, "greeting", "g", Default => "Hello",
                    Help => "Greeting word");
   Set_Use (Hello, "[NAME...]");

   Add_Command (Root, Repeat);
   Add_Flag_Integer (Repeat, "times", "n", Default => 1,
                     Help => "How many times to print TEXT");
   Add_Flag_Bool (Repeat, "number", Help => "Number the lines");
   Require_Args (Repeat, 1, 1);
   Set_Use (Repeat, "TEXT");

   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Execute (Root)));
end Greeter;
