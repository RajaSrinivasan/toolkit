with Ada.Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;

with cmdtree.commands; use cmdtree.commands;
with cmdtree.flags;    use cmdtree.flags;

with Cloner_Config;   use Cloner_Config;
with Cloner_Generate; use Cloner_Generate;
with Cloner_Macros;   use Cloner_Macros;
with Cloner_Util;     use Cloner_Util;

package body Cloner_Commands is

   procedure Collect_Macros (Self : Command; M : out Macro_List) is
      V : constant String_List := Flag_Strings (Self, "macro");
   begin
      for I in 1 .. Natural (V.Length) loop
         Add_Argument (M, V.Element (I));
      end loop;
   end Collect_Macros;

   procedure Run_Create (Self : in out Command; Status : out Exit_Code) is
      M : Macro_List;
   begin
      Collect_Macros (Self, M);
      Create
        (Name     => Arg (Self, 1),
         Dest     => (if Arg_Count (Self) >= 2 then Arg (Self, 2) else ""),
         Template => (if Arg_Count (Self) >= 3 then Arg (Self, 3) else ""),
         Macros   => M,
         Keep     => Flag_Bool (Self, "keep-directives"));
      Status := Success;
   exception
      when E : Cloner_Error =>
         Put_Line (Standard_Error, "Error: " & Ada.Exceptions.Exception_Message (E));
         Status := Failure;
   end Run_Create;

   procedure Run_List (Self : in out Command; Status : out Exit_Code) is
      pragma Unreferenced (Self);
   begin
      declare
         C : constant Catalog := Load;
      begin
         for I in 1 .. Natural (C.Entries.Length) loop
            declare
               E : constant Template_Entry := C.Entries.Element (I);
               Src : constant String := To_String (E.Repo)
                 & (if Length (E.Path) > 0 then " " & To_String (E.Path) else "");
            begin
               Put_Line (To_String (E.Name)
                         & (if E.Is_Default then " (default)" else "")
                         & "  " & Src);
            end;
         end loop;
      end;
      Status := Success;
   exception
      when E : Cloner_Error =>
         Put_Line (Standard_Error, "Error: " & Ada.Exceptions.Exception_Message (E));
         Status := Failure;
   end Run_List;

   procedure Run_Update (Self : in out Command; Status : out Exit_Code) is
      M : Macro_List;
   begin
      Collect_Macros (Self, M);
      Update
        (Project   => Arg (Self, 1),
         Template  => (if Arg_Count (Self) >= 2 then Arg (Self, 2) else ""),
         New_Files => Flag_Bool (Self, "new-files"),
         Replace   => Flag_Bool (Self, "replace"),
         Force     => Flag_Bool (Self, "force"),
         Macros    => M,
         Keep      => Flag_Bool (Self, "keep-directives"));
      Status := Success;
   exception
      when E : Cloner_Error =>
         Put_Line (Standard_Error, "Error: " & Ada.Exceptions.Exception_Message (E));
         Status := Failure;
   end Run_Update;




end Cloner_Commands;
