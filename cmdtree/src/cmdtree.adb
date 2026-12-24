with Ada.Characters.Handling;
with Ada.Command_Line;
with Ada.Text_IO;           use Ada.Text_IO;

with GNAT.Command_Line;
with GNAT.OS_Lib;

with cmdtree.commands;
with cmdtree.help;

package body cmdtree is

   -------------
   -- Execute --
   -------------

   function Execute
     (Root : not null Command_Access;
      Args : String := "") return Exit_Code
   is
      Tokens : String_List;
      After  : String_List;  --  arguments after the first "--"

      --  Result of looking a flag name up for one command.
      type Found_Kind is (Not_Found, User_Flag, Help_Flag, Version_Flag);
      type Found is record
         Kind  : Found_Kind := Not_Found;
         Owner : Command_Access := null;  --  command that declared the flag
         Index : Positive := 1;           --  index in Owner.Flags
      end record;

      Parse_Failed : Boolean := False;
      Message      : Unbounded_String;
      Blamed       : Command_Access := Root;  --  command whose usage is shown

      procedure Fail (Cmd : Command_Access; Text : String) is
      begin
         if not Parse_Failed then
            Parse_Failed := True;
            Message := To_Unbounded_String (Text);
            Blamed := Cmd;
         end if;
      end Fail;

      --  Arguments -------------------------------------------------------

      procedure Split_Args is
         I     : Positive := Args'First;
         Start : Natural;
      begin
         while I <= Args'Last loop
            while I <= Args'Last and then Args (I) = ' ' loop
               I := I + 1;
            end loop;
            if I > Args'Last then
               exit;
            end if;
            Start := I;
            while I <= Args'Last and then Args (I) /= ' ' loop
               I := I + 1;
            end loop;
            Tokens.Append (Args (Start .. I - 1));
         end loop;
      end Split_Args;

      procedure Reset (C : Command_Access) is
      begin
         C.Positionals.Clear;
         for I in C.Flags.First_Index .. C.Flags.Last_Index loop
            declare
               F : Flag renames C.Flags (I);
            begin
               F.Seen := False;
               F.Bool_Value := F.Default_Bool;
               F.Text_Value := F.Default_Text;
               F.Int_Value := F.Default_Int;
               F.List_Value.Clear;
            end;
         end loop;
         for Child of C.Children loop
            Reset (Child);
         end loop;
      end Reset;

      --  Flag lookup -----------------------------------------------------

      function Lookup_Long (C : Command_Access; Name : String) return Found is
         P : Command_Access := C;
      begin
         while P /= null loop
            for I in P.Flags.First_Index .. P.Flags.Last_Index loop
               if To_String (P.Flags (I).Long) = Name
                 and then (P = C or else P.Flags (I).Persistent)
               then
                  return (User_Flag, P, I);
               end if;
            end loop;
            P := P.Parent;
         end loop;
         if Name = "help" then
            return (Help_Flag, null, 1);
         elsif Name = "version" and then C.Parent = null then
            return (Version_Flag, null, 1);
         end if;
         return (others => <>);
      end Lookup_Long;

      function Lookup_Short (C : Command_Access; Name : Character) return Found
      is
         P : Command_Access := C;
         S : constant String := [1 => Name];
      begin
         while P /= null loop
            for I in P.Flags.First_Index .. P.Flags.Last_Index loop
               if To_String (P.Flags (I).Short) = S
                 and then (P = C or else P.Flags (I).Persistent)
               then
                  return (User_Flag, P, I);
               end if;
            end loop;
            P := P.Parent;
         end loop;
         if Name = 'h' then
            return (Help_Flag, null, 1);
         end if;
         return (others => <>);
      end Lookup_Short;

      function Find_Child
        (C : Command_Access; Name : String) return Command_Access
      is
      begin
         for Child of C.Children loop
            if To_String (Child.Name) = Name then
               return Child;
            end if;
         end loop;
         return null;
      end Find_Child;

      --  "--" ends flag parsing. Split the arguments at the first "--":
      --  Tokens keeps the part before it, which GNAT.Command_Line parses,
      --  and After keeps the part after it, which is all positional.
      --  GNAT.Command_Line sections are not used for this, because a second
      --  "--" in the section makes Get_Argument recurse without end.
      procedure Split_At_Dash_Dash is
         Kept : String_List;
         Seen : Boolean := False;
      begin
         for T of Tokens loop
            if Seen then
               After.Append (T);
            elsif T = "--" then
               Seen := True;
            else
               Kept.Append (T);
            end if;
         end loop;
         Tokens := Kept;
      end Split_At_Dash_Dash;

      --  GNAT.Command_Line -----------------------------------------------
      --
      --  Flag parsing is done by the low-level Getopt of GNAT.Command_Line,
      --  with its own Opt_Parser fed by the argument list, so that the
      --  arguments can come from Execute's Args parameter and so that no
      --  global parser state is kept between calls.
      --
      --  The switches string lists every flag Getopt should recognize. "*"
      --  makes Getopt return unrecognized switches and non-switch arguments
      --  instead of raising an error, so cmdtree reports them itself. A flag
      --  that takes a value is declared with "=", which accepts
      --  --flag=value, --flag value, -f=value, and -f value.

      Parser : GNAT.Command_Line.Opt_Parser;

      procedure Add_Switch_Names
        (List : in out Unbounded_String; F : Flag)
      is
         Suffix : constant String :=
           (if F.Kind = Bool_Flag then "" else "=");
      begin
         Append (List, " -" & To_String (F.Long) & Suffix);
         if Length (F.Short) > 0 then
            Append (List, " " & To_String (F.Short) & Suffix);
         end if;
      end Add_Switch_Names;

      --  Switches of every flag in the tree, for selecting the command.
      procedure Add_All (C : Command_Access; List : in out Unbounded_String) is
      begin
         for F of C.Flags loop
            Add_Switch_Names (List, F);
         end loop;
         for Child of C.Children loop
            Add_All (Child, List);
         end loop;
      end Add_All;

      function All_Switches return String is
         List : Unbounded_String := To_Unbounded_String ("*");
      begin
         Add_All (Root, List);
         Append (List, " h -help -version");
         return To_String (List);
      end All_Switches;

      --  Switches visible to the selected command: its own flags, and the
      --  persistent flags of its ancestors.
      function Visible_Switches (Sel : Command_Access) return String is
         List : Unbounded_String := To_Unbounded_String ("*");
         C    : Command_Access := Sel.Parent;
      begin
         for F of Sel.Flags loop
            Add_Switch_Names (List, F);
         end loop;
         while C /= null loop
            for F of C.Flags loop
               if F.Persistent then
                  Add_Switch_Names (List, F);
               end if;
            end loop;
            C := C.Parent;
         end loop;
         Append (List, " h -help");
         if Sel.Parent = null then
            Append (List, " -version");
         end if;
         return To_String (List);
      end Visible_Switches;

      procedure Start_Parser is
         List : constant GNAT.OS_Lib.Argument_List_Access :=
           new GNAT.OS_Lib.Argument_List (1 .. Natural (Tokens.Length));
      begin
         for I in List'Range loop
            List (I) := new String'(Tokens (I));
         end loop;
         GNAT.Command_Line.Initialize_Option_Scan
           (Parser, List);
      end Start_Parser;

      --  Phase 1: select the command ------------------------------------
      --
      --  Let GNAT.Command_Line walk the arguments. It returns the
      --  non-switch arguments, and cmdtree follows each one that names a
      --  subcommand of the current command. A local flag of a subcommand can
      --  therefore appear before the subcommand name.

      function Select_Command return Command_Access is
         C     : Command_Access := Root;
         Stop  : Boolean := False;  --  no more subcommands can be selected
         Sw    : constant String := All_Switches;
         Ch    : Character;
         Full  : Unbounded_String;
      begin
         loop
            Ch := GNAT.Command_Line.Getopt (Sw, Parser => Parser);
            exit when Ch = ASCII.NUL;
            if Ch = '*' then
               Full := To_Unbounded_String
                 (GNAT.Command_Line.Full_Switch (Parser));
               if Length (Full) > 0 and then Element (Full, 1) = '-' then
                  --  An unrecognized switch. Selection ignores it; the
                  --  second pass reports it if it is not valid there.
                  null;
               elsif not Stop and then not C.Children.Is_Empty then
                  declare
                     Child : constant Command_Access :=
                       Find_Child (C, To_String (Full));
                  begin
                     if Child /= null then
                        C := Child;
                     else
                        Stop := True;
                     end if;
                  end;
               else
                  Stop := True;
               end if;
            end if;
         end loop;
         return C;
      exception
         when GNAT.Command_Line.Invalid_Switch
            | GNAT.Command_Line.Invalid_Parameter =>
            return C;
      end Select_Command;

      --  Phase 2: parse flags and positionals for the selected command ---

      Want_Help    : Boolean := False;
      Want_Version : Boolean := False;

      function Lower (S : String) return String is
        (Ada.Characters.Handling.To_Lower (S));

      procedure Set_Value
        (Sel : Command_Access; F : Found; Spelling : String; Value : String)
      is
         Fl : Flag renames F.Owner.Flags (F.Index);
      begin
         case Fl.Kind is
            when Bool_Flag =>
               if Lower (Value) = "true" or else Value = "1" then
                  Fl.Bool_Value := True;
               elsif Lower (Value) = "false" or else Value = "0" then
                  Fl.Bool_Value := False;
               else
                  Fail (Sel, "invalid boolean value """ & Value & """ for "
                        & Spelling);
                  return;
               end if;
            when String_Flag =>
               Fl.Text_Value := To_Unbounded_String (Value);
            when Integer_Flag =>
               begin
                  Fl.Int_Value := Integer'Value (Value);
               exception
                  when Constraint_Error =>
                     Fail (Sel, "invalid integer value """ & Value
                           & """ for " & Spelling);
                     return;
               end;
            when Strings_Flag =>
               Fl.List_Value.Append (Value);
         end case;
         Fl.Seen := True;
      end Set_Value;

      procedure Set_Bool (F : Found) is
      begin
         F.Owner.Flags (F.Index).Bool_Value := True;
         F.Owner.Flags (F.Index).Seen := True;
      end Set_Bool;

      procedure Parse (Sel : Command_Access) is
         Sw    : constant String := Visible_Switches (Sel);
         Ch    : Character;
         Depth : Command_Access := Root;

         --  The switch Getopt returned last, when it was a boolean flag, so
         --  that a following "-=value" can be read as --flag=value.
         Last_Bool : Found := (others => <>);
         Last_Name : Unbounded_String;

         procedure Unknown_Flag (Spelling : String) is
         begin
            Fail (Sel, "unknown flag " & Spelling & " for """
                  & cmdtree.commands.Path (Sel.all) & """");
         end Unknown_Flag;

         procedure Apply_Switch (Full : String; Value : String) is
            F        : Found;
            Spelling : Unbounded_String;
         begin
            if Full'Length > 0 and then Full (Full'First) = '-' then
               F := Lookup_Long (Sel, Full (Full'First + 1 .. Full'Last));
               Spelling := To_Unbounded_String ("-" & Full);
            else
               F := Lookup_Short (Sel, Full (Full'First));
               Spelling := To_Unbounded_String ("-" & Full);
            end if;
            Last_Bool := (others => <>);

            case F.Kind is
               when Not_Found =>
                  Unknown_Flag (To_String (Spelling));
               when Help_Flag =>
                  Want_Help := True;
               when Version_Flag =>
                  if Root.Has_Version then
                     Want_Version := True;
                  else
                     Unknown_Flag (To_String (Spelling));
                  end if;
               when User_Flag =>
                  if F.Owner.Flags (F.Index).Kind = Bool_Flag then
                     Set_Bool (F);
                     Last_Bool := F;
                     Last_Name := Spelling;
                  else
                     Set_Value (Sel, F, To_String (Spelling), Value);
                  end if;
            end case;
         end Apply_Switch;

         --  An argument that Getopt did not recognize as a switch.
         procedure Apply_Other (T : String) is
         begin
            if T'Length >= 2 and then T (T'First) = '-' then
               --  "-=value" right after a boolean flag: --flag=value.
               if T (T'First + 1) = '=' and then Last_Bool.Kind = User_Flag
               then
                  Set_Value (Sel, Last_Bool, To_String (Last_Name),
                             T (T'First + 2 .. T'Last));
                  Last_Bool := (others => <>);
                  return;
               end if;

               --  "-fvalue": a short flag with its value attached.
               if T (T'First + 1) /= '-' then
                  declare
                     F : constant Found :=
                       Lookup_Short (Sel, T (T'First + 1));
                  begin
                     if F.Kind = User_Flag
                       and then F.Owner.Flags (F.Index).Kind /= Bool_Flag
                     then
                        Set_Value (Sel, F, "-" & T (T'First + 1),
                                   T (T'First + 2 .. T'Last));
                        Last_Bool := (others => <>);
                        return;
                     end if;
                  end;
               end if;

               --  An unknown long flag is named without its "=value".
               declare
                  Eq : Natural := 0;
               begin
                  if T'Length > 2 and then T (T'First + 1) = '-' then
                     for K in T'Range loop
                        if T (K) = '=' then
                           Eq := K;
                           exit;
                        end if;
                     end loop;
                  end if;
                  if Eq > 0 then
                     Unknown_Flag (T (T'First .. Eq - 1));
                  else
                     Unknown_Flag (T);
                  end if;
               end;
               Last_Bool := (others => <>);

            elsif Depth /= Sel and then Find_Child (Depth, T) /= null then
               --  A subcommand name on the path to the selected command.
               Depth := Find_Child (Depth, T);
               Last_Bool := (others => <>);
            else
               Sel.Positionals.Append (T);
               Last_Bool := (others => <>);
            end if;
         end Apply_Other;

      begin
         GNAT.Command_Line.Goto_Section ("", Parser);
         loop
            begin
               Ch := GNAT.Command_Line.Getopt (Sw, Parser => Parser);
            exception
               when GNAT.Command_Line.Invalid_Parameter =>
                  declare
                     Full : constant String :=
                       GNAT.Command_Line.Full_Switch (Parser);
                  begin
                     Fail (Sel, "flag -" & Full & " needs a value");
                  end;
                  exit;
            end;
            exit when Ch = ASCII.NUL;

            if Ch = '*' then
               Apply_Other (GNAT.Command_Line.Full_Switch (Parser));
            else
               declare
                  Full  : constant String :=
                    GNAT.Command_Line.Full_Switch (Parser);
                  Value : Unbounded_String;
               begin
                  begin
                     Value := To_Unbounded_String
                       (GNAT.Command_Line.Parameter (Parser));
                  exception
                     when GNAT.Command_Line.Invalid_Parameter =>
                        Value := Null_Unbounded_String;
                  end;
                  Apply_Switch (Full, To_String (Value));
               end;
            end if;
         end loop;

         --  Arguments after "--" are all positional.
         for T of After loop
            Sel.Positionals.Append (T);
         end loop;
      end Parse;

      --  Checks and running ---------------------------------------------

      function Count_Message (Sel : Command_Access) return String is
         N : constant Natural := Natural (Sel.Positionals.Length);
      begin
         if N < Sel.Min_Args then
            if Sel.Min_Args = 1 and then N = 0 then
               return "missing required argument";
            end if;
            return "missing required arguments: expected at least"
              & Natural'Image (Sel.Min_Args) & ", got" & Natural'Image (N);
         elsif N > Sel.Max_Args then
            declare
               Extra : constant String :=
                 Sel.Positionals (Sel.Max_Args + 1);
            begin
               if Sel.Max_Args = 0 then
                  return "unexpected argument """ & Extra & """";
               end if;
               return "too many arguments: unexpected """ & Extra & """";
            end;
         end if;
         return "";
      end Count_Message;

      procedure Report_Error is
      begin
         Put_Line (Standard_Error, "Error: " & To_String (Message));
         New_Line (Standard_Error);
         Put (Standard_Error, cmdtree.help.Usage (Blamed.all));
         Put_Line (Standard_Error,
                   "Use """ & cmdtree.commands.Path (Blamed.all)
                   & " --help"" for help.");
      end Report_Error;

      Sel    : Command_Access;
      Status : Exit_Code := Success;
   begin
      if Root.Parent /= null then
         raise Constraint_Error with "Execute needs the root command";
      end if;

      if Args'Length = 0 then
         for I in 1 .. Ada.Command_Line.Argument_Count loop
            Tokens.Append (Ada.Command_Line.Argument (I));
         end loop;
      else
         Split_Args;
      end if;

      Reset (Root);
      Split_At_Dash_Dash;
      Start_Parser;
      Sel := Select_Command;
      Parse (Sel);
      GNAT.Command_Line.Free (Parser);

      if Parse_Failed then
         Report_Error;
         return Usage;
      end if;

      if Want_Help then
         cmdtree.help.Print_Help (Sel.all);
         return Success;
      end if;

      if Want_Version then
         Put_Line (To_String (Root.Name) & " version "
                   & To_String (Root.Version));
         return Success;
      end if;

      --  An unknown word where a subcommand was expected.
      if not Sel.Children.Is_Empty and then not Sel.Positionals.Is_Empty then
         declare
            First : constant String := Sel.Positionals.First_Element;
            Leaf  : constant Boolean := Sel.Args_Set;
         begin
            if not Leaf then
               Fail (Sel, "unknown command """ & First & """ for """
                     & cmdtree.commands.Path (Sel.all) & """");
               Report_Error;
               return Usage;
            end if;
         end;
      end if;

      if Sel.Args_Set then
         declare
            M : constant String := Count_Message (Sel);
         begin
            if M'Length > 0 then
               Fail (Sel, M & " for """ & cmdtree.commands.Path (Sel.all)
                     & """");
               Report_Error;
               return Usage;
            end if;
         end;
      end if;

      if Sel.Handler /= null then
         Sel.Handler (Sel.all, Status);
         return Status;
      end if;

      if not Sel.Children.Is_Empty then
         --  A command with subcommands and no handler shows its help.
         cmdtree.help.Print_Help (Sel.all);
      end if;
      return Success;
   end Execute;

end cmdtree;
