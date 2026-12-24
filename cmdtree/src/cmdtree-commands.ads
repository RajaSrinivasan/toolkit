package cmdtree.commands is

   --  Building the command tree, and reading the command and its positional
   --  arguments inside a handler.

   function Create
     (Name    : String;
      Short   : String;
      Handler : Run_Handler := null) return Command_Access;
   --  A new command. Name is the word typed on the command line (for the
   --  root, the program name shown in help). Short is the one-line
   --  description shown in the parent's command list. Without a Handler the
   --  command only groups subcommands, or does nothing when run.

   procedure Set_Long (Self : not null Command_Access; Text : String);
   --  Longer description, printed by help before the usage.

   procedure Set_Version (Self : not null Command_Access; Text : String);
   --  Root only. When set, --version on the root prints "<name> version
   --  <text>" and returns Success. On any other command, Constraint_Error.

   procedure Set_Use (Self : not null Command_Access; Text : String);
   --  The positional part of the usage line, for example "NAME [DIRECTORY]".
   --  Without it, usage shows "[ARG...]" when the command accepts
   --  positionals, and the argument count when it requires some.

   procedure Add_Command
     (Parent : not null Command_Access; Child : not null Command_Access);
   --  Make Child a subcommand of Parent. A child can have one parent only.

   procedure Require_Args
     (Self : not null Command_Access; Min : Natural; Max : Natural);
   --  Accept between Min and Max positional arguments. Max = Natural'Last
   --  means no upper bound. Without Require_Args any number is accepted.

   function Name (Self : Command) return String;
   function Path (Self : Command) return String;
   --  The command names from the root to Self, separated by spaces, as used
   --  in usage lines and error messages.

   function Has_Parent (Self : Command) return Boolean;

   function Arg_Count (Self : Command) return Natural;
   function Arg (Self : Command; Index : Positive) return String;
   --  Positional arguments of the selected command, numbered from 1.

end cmdtree.commands;
