with cmdtree; use cmdtree;

package cmdtree_Test_Handlers is

   --  Handlers of the test command tree. Each prints what it saw.

   procedure Run_Root (Self : in out Command; Status : out Exit_Code);
   procedure Run_Hello (Self : in out Command; Status : out Exit_Code);
   procedure Run_Repeat (Self : in out Command; Status : out Exit_Code);
   procedure Run_Count (Self : in out Command; Status : out Exit_Code);
   procedure Run_Fail (Self : in out Command; Status : out Exit_Code);

end cmdtree_Test_Handlers;
