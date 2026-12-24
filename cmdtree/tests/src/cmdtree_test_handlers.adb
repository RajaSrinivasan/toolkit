with Ada.Text_IO; use Ada.Text_IO;

with cmdtree.commands; use cmdtree.commands;
with cmdtree.flags;    use cmdtree.flags;

package body cmdtree_Test_Handlers is

   procedure Show_Common (Self : Command) is
   begin
      Put_Line ("verbose=" & Boolean'Image (Flag_Bool (Self, "verbose")));
   end Show_Common;

   procedure Show_Args (Self : Command) is
   begin
      for I in 1 .. Arg_Count (Self) loop
         Put_Line ("arg" & Positive'Image (I) & "=" & Arg (Self, I));
      end loop;
   end Show_Args;

   --------------
   -- Run_Root --
   --------------

   procedure Run_Root (Self : in out Command; Status : out Exit_Code) is
   begin
      Put_Line ("root");
      Show_Common (Self);
      Put_Line ("color=" & Flag_String (Self, "color"));
      Put_Line ("args=" & Natural'Image (Arg_Count (Self)));
      Status := Success;
   end Run_Root;

   ---------------
   -- Run_Hello --
   ---------------

   procedure Run_Hello (Self : in out Command; Status : out Exit_Code) is
   begin
      Put_Line ("hello");
      Show_Common (Self);
      Put_Line ("shout=" & Boolean'Image (Flag_Bool (Self, "shout")));
      Put_Line ("greeting=" & Flag_String (Self, "greeting"));
      Show_Args (Self);
      Status := Success;
   end Run_Hello;

   ----------------
   -- Run_Repeat --
   ----------------

   procedure Run_Repeat (Self : in out Command; Status : out Exit_Code) is
      Macros : constant String_List := Flag_Strings (Self, "macro");
   begin
      Put_Line ("repeat");
      Show_Common (Self);
      Put_Line ("times=" & Integer'Image (Flag_Integer (Self, "times")));
      Put_Line ("times_changed="
                & Boolean'Image (Flag_Changed (Self, "times")));
      Put_Line ("macros=" & Natural'Image (Natural (Macros.Length)));
      for M of Macros loop
         Put_Line ("macro=" & M);
      end loop;
      Show_Args (Self);
      Status := Success;
   end Run_Repeat;

   ---------------
   -- Run_Count --
   ---------------

   procedure Run_Count (Self : in out Command; Status : out Exit_Code) is
   begin
      Put_Line ("count");
      Put_Line ("args=" & Natural'Image (Arg_Count (Self)));
      Status := Success;
   end Run_Count;

   --------------
   -- Run_Fail --
   --------------

   procedure Run_Fail (Self : in out Command; Status : out Exit_Code) is
      pragma Unreferenced (Self);
   begin
      Put_Line (Standard_Error, "fail: the handler reports a runtime error");
      Status := Failure;
   end Run_Fail;

end cmdtree_Test_Handlers;
