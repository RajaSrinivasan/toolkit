package body cmdtree.flags is


   function Same_Name (F : Flag; Long : String) return Boolean is
     (To_String (F.Long) = Long);

   --  Check a new flag name against the flags already declared on Self and
   --  against the names the library reserves.
   procedure Check_New
     (Self : Command; Long : String; Short : String)
   is
      procedure Bad (Why : String) is
      begin
         raise Flag_Error with
           "command " & To_String (Self.Name) & ": flag " & Long & ": " & Why;
      end Bad;
   begin
      if Long'Length = 0 then
         Bad ("empty name");
      end if;
      if Long (Long'First) = '-' or else Long (Long'Last) = '-' then
         Bad ("name must not start or end with '-'");
      end if;
      for C of Long loop
         if C = ' ' or else C = '=' then
            Bad ("name must not contain spaces or '='");
         end if;
      end loop;
      if Short'Length > 1 then
         Bad ("short name must be one character");
      end if;
      if Short'Length = 1 and then (Short (Short'First) = '-'
                                    or else Short (Short'First) = ' ')
      then
         Bad ("short name must not be '-' or a space");
      end if;

      if Long = "help" or else Short = "h" then
         Bad ("reserved for help");
      end if;
      if Self.Parent = null and then Long = "version" then
         Bad ("reserved for --version on the root");
      end if;

      for F of Self.Flags loop
         if Same_Name (F, Long) then
            Bad ("already declared");
         end if;
         if Short'Length = 1 and then To_String (F.Short) = Short then
            Bad ("short name -" & Short & " already used");
         end if;
      end loop;
   end Check_New;

   procedure Add
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String;
      Persistent : Boolean;
      Kind       : Flag_Kind;
      Help       : String)
   is
      F : Flag;
   begin
      Check_New (Self.all, Long, Short);
      F.Long := To_Unbounded_String (Long);
      F.Short := To_Unbounded_String (Short);
      F.Kind := Kind;
      F.Persistent := Persistent;
      F.Help := To_Unbounded_String (Help);
      Self.Flags.Append (F);
   end Add;

   -------------------
   -- Add_Flag_Bool --
   -------------------

   procedure Add_Flag_Bool
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : Boolean := False;
      Help       : String)
   is
   begin
      Add (Self, Long, Short, Persistent, Bool_Flag, Help);
      Self.Flags (Self.Flags.Last_Index).Default_Bool := Default;
   end Add_Flag_Bool;

   ----------------------
   -- Add_Flag_Integer --
   ----------------------

   procedure Add_Flag_Integer
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : Integer := 0;
      Help       : String)
   is
   begin
      Add (Self, Long, Short, Persistent, Integer_Flag, Help);
      Self.Flags (Self.Flags.Last_Index).Default_Int := Default;
   end Add_Flag_Integer;

   ---------------------
   -- Add_Flag_String --
   ---------------------

   procedure Add_Flag_String
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Default    : String := "";
      Help       : String)
   is
   begin
      Add (Self, Long, Short, Persistent, String_Flag, Help);
      Self.Flags (Self.Flags.Last_Index).Default_Text :=
        To_Unbounded_String (Default);
   end Add_Flag_String;

   ----------------------
   -- Add_Flag_Strings --
   ----------------------

   procedure Add_Flag_Strings
     (Self       : not null Command_Access;
      Long       : String;
      Short      : String := "";
      Persistent : Boolean := False;
      Help       : String)
   is
   begin
      Add (Self, Long, Short, Persistent, Strings_Flag, Help);
   end Add_Flag_Strings;

   --  Find the flag named Long that is visible from Self: declared on Self,
   --  or declared persistent on an ancestor.
   type Location is record
      Found : Boolean := False;
      Owner : Command_Access := null;
      Index : Positive := 1;
   end record;

   function Lookup (Self : Command; Long : String) return Location is
      C : Command_Access := Self.Parent;
   begin
      for I in Self.Flags.First_Index .. Self.Flags.Last_Index loop
         if To_String (Self.Flags (I).Long) = Long then
            return (True, null, I);
         end if;
      end loop;
      while C /= null loop
         for I in C.Flags.First_Index .. C.Flags.Last_Index loop
            if To_String (C.Flags (I).Long) = Long
              and then C.Flags (I).Persistent
            then
               return (True, C, I);
            end if;
         end loop;
         C := C.Parent;
      end loop;
      return (others => <>);
   end Lookup;

   function Get (Self : Command; L : Location) return Flag is
   begin
      if L.Owner = null then
         return Self.Flags (L.Index);
      end if;
      return L.Owner.Flags (L.Index);
   end Get;

   function Find
     (Self : Command; Long : String; Kind : Flag_Kind) return Flag
   is
      L : constant Location := Lookup (Self, Long);
   begin
      if not L.Found then
         raise Flag_Error with
           "command " & To_String (Self.Name) & ": no flag --" & Long;
      end if;
      if Get (Self, L).Kind /= Kind then
         raise Flag_Error with
           "command " & To_String (Self.Name) & ": flag --" & Long
           & " has a different type";
      end if;
      return Get (Self, L);
   end Find;

   ---------------
   -- Flag_Bool --
   ---------------

   function Flag_Bool (Self : Command; Long : String) return Boolean is
      F : constant Flag := Find (Self, Long, Bool_Flag);
   begin
      if F.Seen then
         return F.Bool_Value;
      end if;
      return F.Default_Bool;
   end Flag_Bool;

   ------------------
   -- Flag_Changed --
   ------------------

   function Flag_Changed (Self : Command; Long : String) return Boolean is
      L : constant Location := Lookup (Self, Long);
   begin
      if not L.Found then
         raise Flag_Error with
           "command " & To_String (Self.Name) & ": no flag --" & Long;
      end if;
      return Get (Self, L).Seen;
   end Flag_Changed;

   ------------------
   -- Flag_Integer --
   ------------------

   function Flag_Integer (Self : Command; Long : String) return Integer is
      F : constant Flag := Find (Self, Long, Integer_Flag);
   begin
      if F.Seen then
         return F.Int_Value;
      end if;
      return F.Default_Int;
   end Flag_Integer;

   -----------------
   -- Flag_String --
   -----------------

   function Flag_String (Self : Command; Long : String) return String is
      F : constant Flag := Find (Self, Long, String_Flag);
   begin
      if F.Seen then
         return To_String (F.Text_Value);
      end if;
      return To_String (F.Default_Text);
   end Flag_String;

   ------------------
   -- Flag_Strings --
   ------------------

   function Flag_Strings (Self : Command; Long : String) return String_List is
      L : constant Location := Lookup (Self, Long);
   begin
      if not L.Found then
         raise Flag_Error with
           "command " & To_String (Self.Name) & ": no flag --" & Long;
      end if;
      if Get (Self, L).Kind /= Strings_Flag then
         raise Flag_Error with
           "command " & To_String (Self.Name) & ": flag --" & Long
           & " has a different type";
      end if;
      return Get (Self, L).List_Value;
   end Flag_Strings;

end cmdtree.flags;
