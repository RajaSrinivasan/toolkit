with Ada.Characters.Handling;
with Ada.Command_Line;
with Ada.Text_IO;           use Ada.Text_IO;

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

      --  The flag anywhere in the tree, used to know whether an unknown flag
      --  takes a value while the subcommand is still being selected.
      function Lookup_Anywhere_Long (Name : String) return Found is
         function Visit (C : Command_Access) return Found is
         begin
            for I in C.Flags.First_Index .. C.Flags.Last_Index loop
               if To_String (C.Flags (I).Long) = Name then
                  return (User_Flag, C, I);
               end if;
            end loop;
            for Child of C.Children loop
               declare
                  R : constant Found := Visit (Child);
               begin
                  if R.Kind /= Not_Found then
                     return R;
                  end if;
               end;
            end loop;
            return (others => <>);
         end Visit;
      begin
         if Name = "help" or else Name = "version" then
            return (Help_Flag, null, 1);
         end if;
         return Visit (Root);
      end Lookup_Anywhere_Long;

      function Lookup_Anywhere_Short (Name : Character) return Found is
         function Visit (C : Command_Access) return Found is
            S : constant String := [1 => Name];
         begin
            for I in C.Flags.First_Index .. C.Flags.Last_Index loop
               if To_String (C.Flags (I).Short) = S then
                  return (User_Flag, C, I);
               end if;
            end loop;
            for Child of C.Children loop
               declare
                  R : constant Found := Visit (Child);
               begin
                  if R.Kind /= Not_Found then
                     return R;
                  end if;
               end;
            end loop;
            return (others => <>);
         end Visit;
      begin
         if Name = 'h' then
            return (Help_Flag, null, 1);
         end if;
         return Visit (Root);
      end Lookup_Anywhere_Short;

      function Takes_Value (F : Found) return Boolean is
      begin
         return F.Kind = User_Flag
           and then F.Owner.Flags (F.Index).Kind /= Bool_Flag;
      end Takes_Value;

      function Is_Flag_Token (T : String) return Boolean is
        (T'Length >= 2 and then T (T'First) = '-');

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

      --  Phase 1: select the command ------------------------------------
      --
      --  Walk the tokens, skipping flags and their values, and follow every
      --  token that names a child of the current command. A local flag of a
      --  subcommand can therefore appear before the subcommand name.

      function Select_Command return Command_Access is
         C    : Command_Access := Root;
         I    : Positive := 1;
         N    : constant Natural := Natural (Tokens.Length);
         Stop : Boolean := False;  --  no more subcommands can be selected

         function Tok (K : Positive) return String is (Tokens (K));

         --  Skip the value of a flag, if the flag takes one and the value is
         --  in the next token.
         procedure Skip_Value (F : Found; Has_Inline : Boolean) is
         begin
            if Takes_Value (F) and then not Has_Inline and then I < N then
               I := I + 1;
            end if;
         end Skip_Value;

      begin
         while I <= N loop
            declare
               T : constant String := Tok (I);
            begin
               if T = "--" then
                  exit;
               elsif Is_Flag_Token (T) then
                  if T (T'First + 1) = '-' then
                     --  Long flag: --name or --name=value
                     declare
                        Body_Text : constant String :=
                          T (T'First + 2 .. T'Last);
                        Eq        : constant Natural :=
                          Ada.Strings.Unbounded.Index
                            (To_Unbounded_String (Body_Text), "=");
                        Name      : constant String :=
                          (if Eq = 0 then Body_Text
                           else Body_Text
                             (Body_Text'First .. Body_Text'First + Eq - 2));
                        F         : Found := Lookup_Long (C, Name);
                     begin
                        if F.Kind = Not_Found then
                           F := Lookup_Anywhere_Long (Name);
                        end if;
                        Skip_Value (F, Eq /= 0);
                     end;
                  else
                     --  Short flags: -x, -x=value, -xvalue, -xyz
                     declare
                        Rest : constant String := T (T'First + 1 .. T'Last);
                        F    : Found :=
                          Lookup_Short (C, Rest (Rest'First));
                     begin
                        if F.Kind = Not_Found then
                           F := Lookup_Anywhere_Short (Rest (Rest'First));
                        end if;
                        if Rest'Length = 1 then
                           Skip_Value (F, False);
                        elsif Rest (Rest'First + 1) = '=' then
                           null;  --  inline value
                        elsif Takes_Value (F) then
                           null;  --  attached value
                        else
                           --  Grouped booleans: a value flag ends the group.
                           for K in Rest'First + 1 .. Rest'Last loop
                              declare
                                 G : Found := Lookup_Short (C, Rest (K));
                              begin
                                 if G.Kind = Not_Found then
                                    G := Lookup_Anywhere_Short (Rest (K));
                                 end if;
                                 if Takes_Value (G) then
                                    exit;
                                 end if;
                              end;
                           end loop;
                        end if;
                     end;
                  end if;
               elsif not Stop and then not C.Children.Is_Empty then
                  declare
                     Child : constant Command_Access := Find_Child (C, T);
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
            end;
            I := I + 1;
         end loop;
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
         N         : constant Natural := Natural (Tokens.Length);
         I         : Positive := 1;
         Only_Args : Boolean := False;  --  "--" seen
         Depth     : Command_Access := Root;

         function Tok (K : Positive) return String is (Tokens (K));

         procedure Unknown_Flag (Spelling : String) is
         begin
            Fail (Sel, "unknown flag " & Spelling & " for """
                  & cmdtree.commands.Path (Sel.all) & """");
         end Unknown_Flag;

         --  Apply one flag. Inline is set when the value was written after
         --  "=" or attached. Returns nothing; errors are recorded.
         procedure Apply
           (F        : Found;
            Spelling : String;
            Inline   : Boolean;
            Value    : String)
         is
            V     : Unbounded_String := To_Unbounded_String (Value);
            Is_In : Boolean := Inline;
         begin
            case F.Kind is
               when Not_Found =>
                  Unknown_Flag (Spelling);
               when Help_Flag =>
                  if Is_In then
                     Fail (Sel, "flag " & Spelling & " takes no value");
                  else
                     Want_Help := True;
                  end if;
               when Version_Flag =>
                  if Is_In then
                     Fail (Sel, "flag " & Spelling & " takes no value");
                  elsif Root.Has_Version then
                     Want_Version := True;
                  else
                     Unknown_Flag (Spelling);
                  end if;
               when User_Flag =>
                  if F.Owner.Flags (F.Index).Kind = Bool_Flag then
                     if Is_In then
                        Set_Value (Sel, F, Spelling, Value);
                     else
                        Set_Bool (F);
                     end if;
                  else
                     if not Is_In then
                        if I < N then
                           I := I + 1;
                           V := To_Unbounded_String (Tok (I));
                           Is_In := True;
                        else
                           Fail (Sel, "flag " & Spelling & " needs a value");
                           return;
                        end if;
                     end if;
                     Set_Value (Sel, F, Spelling, To_String (V));
                  end if;
            end case;
         end Apply;

      begin
         while I <= N loop
            declare
               T : constant String := Tok (I);
            begin
               if not Only_Args and then T = "--" then
                  Only_Args := True;
               elsif not Only_Args and then Is_Flag_Token (T) then
                  if T (T'First + 1) = '-' then
                     declare
                        Body_Text : constant String :=
                          T (T'First + 2 .. T'Last);
                        Eq        : Natural := 0;
                     begin
                        for K in Body_Text'Range loop
                           if Body_Text (K) = '=' then
                              Eq := K;
                              exit;
                           end if;
                        end loop;
                        if Eq = 0 then
                           Apply (Lookup_Long (Sel, Body_Text), T,
                                  False, "");
                        else
                           Apply (Lookup_Long
                                    (Sel, Body_Text
                                       (Body_Text'First .. Eq - 1)),
                                  "--" & Body_Text
                                    (Body_Text'First .. Eq - 1),
                                  True, Body_Text (Eq + 1 .. Body_Text'Last));
                        end if;
                     end;
                  else
                     declare
                        Rest : constant String := T (T'First + 1 .. T'Last);
                        F    : constant Found :=
                          Lookup_Short (Sel, Rest (Rest'First));
                        Sp   : constant String :=
                          "-" & Rest (Rest'First);
                     begin
                        if Rest'Length = 1 then
                           Apply (F, Sp, False, "");
                        elsif Rest (Rest'First + 1) = '=' then
                           Apply (F, Sp, True,
                                  Rest (Rest'First + 2 .. Rest'Last));
                        elsif Takes_Value (F) or else F.Kind = Not_Found then
                           if F.Kind = Not_Found then
                              --  Unknown short flag. If the rest looks like
                              --  a group of booleans, report the first one.
                              null;
                           end if;
                           Apply (F, Sp, True,
                                  Rest (Rest'First + 1 .. Rest'Last));
                        else
                           --  Grouped boolean short flags.
                           Apply (F, Sp, False, "");
                           for K in Rest'First + 1 .. Rest'Last loop
                              declare
                                 G : constant Found :=
                                   Lookup_Short (Sel, Rest (K));
                              begin
                                 if Takes_Value (G) then
                                    Apply (G, "-" & Rest (K),
                                           K < Rest'Last,
                                           (if K < Rest'Last
                                            then Rest (K + 1 .. Rest'Last)
                                            else ""));
                                    exit;
                                 end if;
                                 Apply (G, "-" & Rest (K), False, "");
                              end;
                           end loop;
                        end if;
                     end;
                  end if;
               elsif not Only_Args and then Depth /= Sel
                 and then Find_Child (Depth, T) /= null
               then
                  --  A subcommand name on the path to the selected command.
                  --  After "--" the token is a positional argument instead.
                  Depth := Find_Child (Depth, T);
               else
                  Sel.Positionals.Append (T);
               end if;
            end;
            I := I + 1;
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
      Sel := Select_Command;
      Parse (Sel);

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
