with Ada.Text_IO;           use Ada.Text_IO;

with cmdtree.commands;

package body cmdtree.help is

   LF : constant String := [1 => ASCII.LF];

   function Image (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return (if S (S'First) = ' ' then S (S'First + 1 .. S'Last) else S);
   end Image;

   function Pad (S : String; Width : Natural) return String is
   begin
      return S & [1 .. Width - S'Length + 3 => ' '];
   end Pad;

   --  The positional part of a usage line.
   function Positionals (Self : Command) return String is
   begin
      if Length (Self.Use_Text) > 0 then
         return " " & To_String (Self.Use_Text);
      end if;
      if not Self.Args_Set then
         return " [ARG...]";
      end if;
      if Self.Max_Args = 0 then
         return "";
      elsif Self.Min_Args = 0 and then Self.Max_Args = Natural'Last then
         return " [ARG...]";
      elsif Self.Min_Args = Self.Max_Args then
         return (if Self.Min_Args = 1 then " ARG"
                 else " ARG{" & Image (Self.Min_Args) & "}");
      elsif Self.Max_Args = Natural'Last then
         return (if Self.Min_Args = 1 then " ARG [ARG...]"
                 else " ARG{" & Image (Self.Min_Args) & "} [ARG...]");
      elsif Self.Min_Args = 0 then
         return " [ARG...]";
      else
         return " ARG{" & Image (Self.Min_Args) & ".."
           & Image (Self.Max_Args) & "}";
      end if;
   end Positionals;

   -----------
   -- Usage --
   -----------

   function Usage (Self : Command) return String is
      Path   : constant String := cmdtree.commands.Path (Self);
      Result : Unbounded_String;
   begin
      Append (Result, "Usage:" & LF);
      if not Self.Children.Is_Empty and then Self.Handler /= null then
         Append (Result, "  " & Path & " [flags]"
                 & (if Self.Args_Set or else Length (Self.Use_Text) > 0
                    then Positionals (Self) else "") & LF);
         Append (Result, "  " & Path & " [flags] <command> [flags] [ARG...]"
                 & LF);
      elsif not Self.Children.Is_Empty then
         Append (Result, "  " & Path & " [flags] <command> [flags] [ARG...]"
                 & LF);
      else
         Append (Result, "  " & Path & " [flags]" & Positionals (Self) & LF);
      end if;
      return To_String (Result);
   end Usage;

   type Line_List is record
      Left  : String_List;
      Right : String_List;
   end record;

   procedure Add_Line (L : in out Line_List; Left, Right : String) is
   begin
      L.Left.Append (Left);
      L.Right.Append (Right);
   end Add_Line;

   function Flag_Left (F : Flag) return String is
      S : constant String := To_String (F.Short);
      N : constant String := "--" & To_String (F.Long);
   begin
      if S'Length = 0 then
         return "    " & N;
      end if;
      return "-" & S & ", " & N;
   end Flag_Left;

   function Flag_Right (F : Flag) return String is
      H : constant String := To_String (F.Help);
   begin
      case F.Kind is
         when String_Flag =>
            if Length (F.Default_Text) > 0 then
               return H & " (default " & To_String (F.Default_Text) & ")";
            end if;
         when Integer_Flag =>
            if F.Default_Int /= 0 then
               return H & " (default " & Image (F.Default_Int) & ")";
            end if;
         when Bool_Flag =>
            if F.Default_Bool then
               return H & " (default true)";
            end if;
         when Strings_Flag =>
            null;
      end case;
      return H;
   end Flag_Right;

   function Render (Title : String; L : Line_List) return String is
      Width  : Natural := 0;
      Result : Unbounded_String;
   begin
      if L.Left.Is_Empty then
         return "";
      end if;
      for S of L.Left loop
         Width := Natural'Max (Width, S'Length);
      end loop;
      Append (Result, LF & Title & ":" & LF);
      for I in L.Left.First_Index .. L.Left.Last_Index loop
         Append (Result, "  " & Pad (L.Left (I), Width) & " "
                 & L.Right (I) & LF);
      end loop;
      return To_String (Result);
   end Render;

   ----------
   -- Help --
   ----------

   function Help (Self : Command) return String is
      Result   : Unbounded_String;
      Commands : Line_List;
      Local    : Line_List;
      Global   : Line_List;
      C        : Command_Access;
      Is_Root  : constant Boolean := Self.Parent = null;
   begin
      if Length (Self.Long) > 0 then
         Append (Result, To_String (Self.Long) & LF & LF);
      elsif Length (Self.Short) > 0 then
         Append (Result, To_String (Self.Short) & LF & LF);
      end if;
      Append (Result, Usage (Self));

      for Child of Self.Children loop
         Add_Line (Commands, To_String (Child.Name), To_String (Child.Short));
      end loop;
      Append (Result, Render ("Available Commands", Commands));

      for F of Self.Flags loop
         Add_Line (Local, Flag_Left (F), Flag_Right (F));
      end loop;
      Add_Line (Local, "-h, --help", "Show help for this command");
      if Is_Root and then Self.Has_Version then
         Add_Line (Local, "    --version", "Show the version");
      end if;
      Append (Result,
              Render ((if Is_Root then "Flags" else "Flags"), Local));

      --  Persistent flags declared on ancestors.
      C := Self.Parent;
      while C /= null loop
         for F of C.Flags loop
            if F.Persistent then
               Add_Line (Global, Flag_Left (F), Flag_Right (F));
            end if;
         end loop;
         C := C.Parent;
      end loop;
      Append (Result, Render ("Global Flags", Global));

      if not Self.Children.Is_Empty then
         Append (Result, LF & "Use """ & cmdtree.commands.Path (Self)
                 & " <command> --help"" for more information about a command."
                 & LF);
      end if;
      return To_String (Result);
   end Help;

   ----------------
   -- Print_Help --
   ----------------

   procedure Print_Help (Self : Command) is
   begin
      Put (Help (Self));
   end Print_Help;

   -----------------
   -- Print_Usage --
   -----------------

   procedure Print_Usage (Self : Command) is
   begin
      Put (Usage (Self));
   end Print_Usage;

end cmdtree.help;
