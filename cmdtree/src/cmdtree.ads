with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package cmdtree is

   --  cmdtree: a Cobra-style command tree library for Ada command-line tools.
   --
   --  The root package holds the shared types: exit codes, the command type,
   --  the run handler, the list type returned by repeatable flags, and
   --  Execute. The tree is built with cmdtree.commands, flags are declared
   --  and read with cmdtree.flags, and the generated help and usage text is
   --  in cmdtree.help.

   type Exit_Code is range 0 .. 255;
   Success : constant Exit_Code := 0;  --  ran, or printed help or version
   Failure : constant Exit_Code := 1;  --  a handler reported a runtime error
   Usage   : constant Exit_Code := 2;  --  the command line was not accepted

   type Command is limited private;
   type Command_Access is access all Command;

   type Run_Handler is access procedure
     (Self : in out Command; Status : out Exit_Code);

   --  The values of a repeatable string flag, in the order given.
   package String_Lists is new Ada.Containers.Indefinite_Vectors
     (Positive, String);
   subtype String_List is String_Lists.Vector;

   function Execute
     (Root : not null Command_Access;
      Args : String := "") return Exit_Code;
   --  Parse the command line, select the command, check flags and
   --  positionals, print help or the version when asked, and otherwise call
   --  the handler of the selected command.
   --
   --  When Args is empty, the arguments come from Ada.Command_Line.
   --  Otherwise Args is split on spaces, so it cannot carry an argument that
   --  contains spaces.
   --
   --  Help and --version print to Standard_Output and return Success.
   --  A parse error prints "Error: ..." and the usage of the command to
   --  Standard_Error and returns Usage.
   --  A handler reports a runtime error by setting Status to Failure.

private

   type Flag_Kind is (Bool_Flag, String_Flag, Integer_Flag, Strings_Flag);

   type Flag is record
      Long         : Unbounded_String;
      Short        : Unbounded_String;  --  "" when the flag has no short form
      Kind         : Flag_Kind;
      Persistent   : Boolean := False;
      Help         : Unbounded_String;
      Default_Bool : Boolean := False;
      Default_Text : Unbounded_String;
      Default_Int  : Integer := 0;
      --  Parsed state, reset at the start of every Execute.
      Seen         : Boolean := False;
      Bool_Value   : Boolean := False;
      Text_Value   : Unbounded_String;
      Int_Value    : Integer := 0;
      List_Value   : String_List;
   end record;

   package Flag_Vectors is new Ada.Containers.Indefinite_Vectors
     (Positive, Flag);
   package Command_Vectors is new Ada.Containers.Indefinite_Vectors
     (Positive, Command_Access);

   type Command is limited record
      Name        : Unbounded_String;
      Short       : Unbounded_String;  --  one-line description
      Long        : Unbounded_String;  --  longer description, optional
      Version     : Unbounded_String;  --  root only
      Has_Version : Boolean := False;
      Handler     : Run_Handler := null;
      Parent      : Command_Access := null;
      Children    : Command_Vectors.Vector;
      Flags       : Flag_Vectors.Vector;
      Args_Set    : Boolean := False;
      Min_Args    : Natural := 0;
      Max_Args    : Natural := Natural'Last;
      Use_Text    : Unbounded_String;  --  positional part of the usage line
      Positionals : String_List;
   end record;

end cmdtree;
