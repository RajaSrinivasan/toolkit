package cmdtree.flags is

   --  Declaring flags on a command, and reading their values in a handler.
   --
   --  A local flag (Persistent => False) is accepted only on the command that
   --  declares it. A persistent flag is accepted on that command and on all
   --  of its subcommands, before or after the subcommand name.
   --
   --  Spellings: --name, --name=value, --name value, -n, -n=value, -n value,
   --  and -nvalue. A boolean flag takes no value and is True when given;
   --  --name=true and --name=false are accepted too. Grouped boolean short
   --  flags such as -vh are accepted.
   --
   --  Long is the flag name without the leading "--". Short is one character
   --  without the leading "-", or "" for none. "help", "h", "version" (on the
   --  root) and their short forms are reserved by the library.

   Flag_Error : exception;
   --  Raised by the Add_Flag_* procedures for an invalid, reserved, or
   --  duplicate flag name. This is a mistake in the program, not in the
   --  command line.

   procedure Add_Flag_Bool
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : Boolean := False;
      Help       : String);

   procedure Add_Flag_String
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : String := "";
      Help       : String);

   procedure Add_Flag_Integer
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : Integer := 0;
      Help       : String);

   procedure Add_Flag_Strings
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Help       : String);
   --  Repeatable. Each occurrence appends one value.

   function Flag_Bool (Self : Command; Long : String) return Boolean;
   function Flag_String (Self : Command; Long : String) return String;
   function Flag_Integer (Self : Command; Long : String) return Integer;
   function Flag_Strings (Self : Command; Long : String) return String_List;
   --  The parsed value, or the default when the flag was not given. Self may
   --  be the selected command or any of its ancestors, so a handler can read
   --  a persistent flag declared on the root. Flag_Error when no visible
   --  flag has that name, or when the flag has another type.

   function Flag_Changed (Self : Command; Long : String) return Boolean;
   --  True when the flag was given on the command line.

end cmdtree.flags;
