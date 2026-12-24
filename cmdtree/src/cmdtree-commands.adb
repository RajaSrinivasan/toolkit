package body cmdtree.commands is

   ----------------
   -- Add_Command --
   ----------------

   procedure Add_Command
     (Parent : not null Command_Access; Child : not null Command_Access)
   is
   begin
      if Child.Parent /= null then
         raise Constraint_Error with
           "command " & To_String (Child.Name) & " already has a parent";
      end if;
      if Child = Parent then
         raise Constraint_Error with "a command cannot be its own child";
      end if;
      Child.Parent := Parent;
      Parent.Children.Append (Child);
   end Add_Command;

   ---------------
   -- Arg_Count --
   ---------------

   function Arg_Count (Self : Command) return Natural is
   begin
      return Natural (Self.Positionals.Length);
   end Arg_Count;

   ---------
   -- Arg --
   ---------

   function Arg (Self : Command; Index : Positive) return String is
   begin
      return Self.Positionals.Element (Index);
   end Arg;

   ------------
   -- Create --
   ------------

   function Create
     (Name    : String;
      Short   : String;
      Handler : Run_Handler := null) return Command_Access
   is
      Result : constant Command_Access := new Command;
   begin
      if Name'Length = 0 then
         raise Constraint_Error with "a command needs a name";
      end if;
      Result.Name := To_Unbounded_String (Name);
      Result.Short := To_Unbounded_String (Short);
      Result.Handler := Handler;
      return Result;
   end Create;

   ----------------
   -- Has_Parent --
   ----------------

   function Has_Parent (Self : Command) return Boolean is
   begin
      return Self.Parent /= null;
   end Has_Parent;

   ----------
   -- Name --
   ----------

   function Name (Self : Command) return String is
   begin
      return To_String (Self.Name);
   end Name;

   ----------
   -- Path --
   ----------

   function Path (Self : Command) return String is
   begin
      if Self.Parent = null then
         return To_String (Self.Name);
      end if;
      return Path (Self.Parent.all) & " " & To_String (Self.Name);
   end Path;

   ------------------
   -- Require_Args --
   ------------------

   procedure Require_Args
     (Self : not null Command_Access; Min : Natural; Max : Natural)
   is
   begin
      if Min > Max then
         raise Constraint_Error with "Require_Args: Min is greater than Max";
      end if;
      Self.Args_Set := True;
      Self.Min_Args := Min;
      Self.Max_Args := Max;
   end Require_Args;

   --------------
   -- Set_Long --
   --------------

   procedure Set_Long (Self : not null Command_Access; Text : String) is
   begin
      Self.Long := To_Unbounded_String (Text);
   end Set_Long;

   -------------
   -- Set_Use --
   -------------

   procedure Set_Use (Self : not null Command_Access; Text : String) is
   begin
      Self.Use_Text := To_Unbounded_String (Text);
   end Set_Use;

   -----------------
   -- Set_Version --
   -----------------

   procedure Set_Version (Self : not null Command_Access; Text : String) is
   begin
      if Self.Parent /= null then
         raise Constraint_Error with
           "Set_Version is allowed on the root command only";
      end if;
      Self.Version := To_Unbounded_String (Text);
      Self.Has_Version := True;
   end Set_Version;

end cmdtree.commands;
