package cmdtree.help is

   --  Help and usage text generated from the command tree.

   function Usage (Self : Command) return String;
   --  The "Usage:" block for Self, ending with a line feed.

   function Help (Self : Command) return String;
   --  The full help for Self: description, usage, subcommands, local flags,
   --  and flags inherited from parents. Ends with a line feed.

   procedure Print_Help (Self : Command);
   --  Write Help (Self) to Standard_Output.

   procedure Print_Usage (Self : Command);
   --  Write Usage (Self) to Standard_Output.

end cmdtree.help;
