with cmdtree; use cmdtree;

package Greeter_Handlers is

   --  Handlers of the greeter commands.

   procedure Run_Hello (Self : in out Command; Status : out Exit_Code);
   --  greeter hello [NAME...]: greet each NAME, or "world" when none is given.

   procedure Run_Repeat (Self : in out Command; Status : out Exit_Code);
   --  greeter repeat TEXT: print TEXT --times times (default 1).

end Greeter_Handlers;
