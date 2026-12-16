with Ada.Command_Line;
with Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with GNAT.Command_Line;

with cli;
with impl;

procedure Codemd is

   procedure Process_File (inpfile : String) is
      use Ada.Strings.Unbounded;
      Read_Path : Unbounded_String := To_Unbounded_String (inpfile);
      Temp_Dir  : Unbounded_String := Null_Unbounded_String;
      Formatted : Boolean := False;

      procedure Release is
      begin
         if Formatted then
            impl.Release_Formatted_Copy (Temp_Dir);
            Formatted := False;
         end if;
      end Release;
   begin
      -- Format before any listing text is written, so a missing gnatformat
      -- or a rejected source does not emit a partial listing. Execute never
      -- reaches this procedure. Non-Ada files are not copied or formatted.
      if cli.Gnatformat and then impl.Is_Ada_Source (inpfile) then
         impl.Format_Ada_Copy (inpfile, Read_Path, Temp_Dir);
         Formatted := True;
      end if;

      Put_Line ("Processing file " & inpfile);
      if cli.extractSection.all'Length > 1 then
         impl.Extract
           (inpfile,
            cli.extractSection.all,
            caption      => cli.caption,
            content_path => To_String (Read_Path));
      else
         if cli.lineno_from > 0 then
            impl.Extract
              (inpfile,
               cli.lineno_from,
               cli.linecount,
               cli.caption,
               content_path => To_String (Read_Path));
         else
            impl.Extract
              (inpfile,
               caption      => cli.caption,
               content_path => To_String (Read_Path));
         end if;
      end if;
      Release;
   exception
      when others =>
         Release;
         raise;
   end Process_File;

begin
   cli.ProcessCommandLine;

   if cli.Exec.all'Length >= 1 then
      pragma Debug (Put_Line ("Executing " & cli.exec.all));
      impl.Execute (cli.Exec.all, cli.lineno_from, cli.linecount);
      return;
   end if;

   loop
      declare
         inpfile : constant String := cli.GetNextArgument;
      begin
         if inpfile'Length < 1 then
            pragma Debug (Put_Line ("Please provide an input file"));
            return;
         end if;
         Process_File (inpfile);
      end;
   end loop;
exception
   when impl.Format_Error =>
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when GNAT.Command_Line.Exit_From_Command_Line =>
      null;
end Codemd;
