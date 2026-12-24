with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;

with cmdtree.commands; use cmdtree.commands;
with cmdtree.flags;    use cmdtree.flags;

package body Greeter_Handlers is

   function Trim (S : String) return String is
     (Ada.Strings.Fixed.Trim (S, Ada.Strings.Both));

   procedure Verbose_Note (Self : Command; Text : String) is
   begin
      if Flag_Bool (Self, "verbose") then
         Put_Line ("[" & Text & "]");
      end if;
   end Verbose_Note;

   ---------------
   -- Run_Hello --
   ---------------

   procedure Run_Hello (Self : in out Command; Status : out Exit_Code) is
      Greeting : constant String := Flag_String (Self, "greeting");

      procedure Say (Who : String) is
         Line : constant String := Greeting & ", " & Who & "!";
      begin
         if Flag_Bool (Self, "shout") then
            Put_Line (Ada.Characters.Handling.To_Upper (Line));
         else
            Put_Line (Line);
         end if;
      end Say;

   begin
      Verbose_Note (Self, "hello, greeting " & Greeting);
      if Arg_Count (Self) = 0 then
         Say ("world");
      else
         for I in 1 .. Arg_Count (Self) loop
            Say (Arg (Self, I));
         end loop;
      end if;
      Status := Success;
   end Run_Hello;

   ----------------
   -- Run_Repeat --
   ----------------

   procedure Run_Repeat (Self : in out Command; Status : out Exit_Code) is
      Times : constant Integer := Flag_Integer (Self, "times");
      Text  : constant String := Arg (Self, 1);
   begin
      if Times < 0 then
         Put_Line (Standard_Error,
                   "Error: --times must not be negative for "
                   & """greeter repeat""");
         Status := Failure;
         return;
      end if;
      Verbose_Note (Self, "repeat" & Integer'Image (Times) & " times");
      for I in 1 .. Times loop
         if Flag_Bool (Self, "number") then
            Put (Trim (Integer'Image (I)) & ": ");
         end if;
         Put_Line (Text);
      end loop;
      Status := Success;
   end Run_Repeat;

end Greeter_Handlers;
