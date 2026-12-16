with Ada.Text_IO; use Ada.Text_IO;

with Ada.Directories;
with Ada.Strings.Fixed;       use Ada.Strings.Fixed;
with Ada.Strings.Unbounded;   use Ada.Strings.Unbounded;
with Ada.Characters.Handling; use Ada.Characters.Handling;

with cli;
with GNAT.OS_Lib; use GNAT.OS_Lib;
with GNAT.Directory_Operations; use GNAT.Directory_Operations;

with GNAT.Regpat; use GNAT.Regpat;
with GNAT.Expect;

package body impl is
   use GNAT.Strings;

   -- Temporary copies live under TMPDIR (or /tmp) and are named so a cleanup
   -- never deletes anything that was not created here. These objects have to
   -- precede the subprogram bodies.
   Temp_Prefix : constant String := "codemd-gnatformat-";
   Temp_Serial : Natural := 0;

   -- codemd: begin segment=patterns caption="Patterns for codemd directives"
   cmdid      : constant String := "codemd" & ":";

   strpat     : constant Pattern_Matcher := Compile ('"' & "(.+)" & '"');

   beginpat   : constant Pattern_Matcher :=
     Compile (cmdid & " +begin" & " +segment=([a-zA-Z0-9]+)" );
   endpat     : constant Pattern_Matcher := Compile (cmdid & " +end");
   skippat    : constant Pattern_Matcher := Compile (cmdid & " +skipbegin");
   skipendpat : constant Pattern_Matcher := Compile (cmdid & " +skipend");

   captionpat : constant Pattern_Matcher := Compile (" +caption=" & '"' & "(.+)" & '"')  ;

   -- codemd: end

   -- Shown between Ada fences. Two spaces after "--" keep the marker an Ada
   -- comment while staying visibly distinct from source comments.
   Ada_Skip_Marker : constant String := "--  ...skipped...";

   function Number_Image (Value : Integer) return String is
      Image : constant String := Integer'Image (Value);
   begin
      if Image'Length > 0 and then Image (Image'First) = ' ' then
         return Image (Image'First + 1 .. Image'Last);
      end if;
      return Image;
   end Number_Image;

   -- Quarto listing ids are #lst-<name>. Segment names are alphanumeric;
   -- anything else becomes a single hyphen so the id stays a valid HTML id.
   function Listing_Id (Segment_Name : String) return String is
      function Sanitize (Source : String) return String is
         Buffer : String (1 .. Source'Length);
         Length : Natural := 0;
      begin
         for C of Source loop
            if Is_Alphanumeric (C) or else C = '_' or else C = '-' then
               Length := Length + 1;
               Buffer (Length) := C;
            elsif Length > 0 and then Buffer (Length) /= '-' then
               Length := Length + 1;
               Buffer (Length) := '-';
            end if;
         end loop;
         while Length > 0 and then Buffer (Length) = '-' loop
            Length := Length - 1;
         end loop;
         if Length = 0 then
            return "segment";
         end if;
         return Buffer (1 .. Length);
      end Sanitize;
   begin
      return "lst-" & Sanitize (Segment_Name);
   end Listing_Id;

   function Segment_Caption
     (Name : String; Caption : GNAT.Strings.String_Access) return String is
   begin
      if GNAT.Strings."/=" (Caption, null) and then Caption.all'Length > 0 then
         return Caption.all;
      end if;
      return Name;
   end Segment_Caption;

   function Is_Ada_Source (Filename : String) return Boolean is
      Extension : constant String :=
        GNAT.Directory_Operations.File_Extension (Filename);
   begin
      return Extension = ".adb" or else Extension = ".ads";
   end Is_Ada_Source;

   function Temporary_Root return String is
      Env : GNAT.OS_Lib.String_Access := GNAT.OS_Lib.Getenv ("TMPDIR");
   begin
      if GNAT.OS_Lib."=" (Env, null) or else Env.all'Length = 0 then
         if GNAT.OS_Lib."/=" (Env, null) then
            GNAT.OS_Lib.Free (Env);
         end if;
         return "/tmp";
      end if;
      declare
         Value : constant String := Env.all;
      begin
         GNAT.OS_Lib.Free (Env);
         return Value;
      end;
   end Temporary_Root;

   procedure Delete_Tree (Dir : String) is
      use Ada.Directories;
      Directory : GNAT.Directory_Operations.Dir_Type;
      Opened    : Boolean := False;
      Item      : String (1 .. 1024);
      Last      : Natural;
   begin
      if Dir'Length = 0 or else not Exists (Dir) then
         return;
      end if;

      declare
         Name : constant String := Simple_Name (Dir);
      begin
         if Name'Length < Temp_Prefix'Length
           or else Name (Name'First .. Name'First + Temp_Prefix'Length - 1)
           /= Temp_Prefix
         then
            Put_Line (Standard_Error, "codemd: refusing to remove " & Dir);
            return;
         end if;
      end;

      GNAT.Directory_Operations.Open (Directory, Dir);
      Opened := True;
      loop
         GNAT.Directory_Operations.Read (Directory, Item, Last);
         exit when Last = 0;
         if Item (1 .. Last) /= "." and then Item (1 .. Last) /= ".." then
            Delete_File
              (Dir & GNAT.Directory_Operations.Dir_Separator & Item (1 .. Last));
         end if;
      end loop;
      GNAT.Directory_Operations.Close (Directory);
      Opened := False;
      Delete_Directory (Dir);
   exception
      when others =>
         if Opened then
            GNAT.Directory_Operations.Close (Directory);
         end if;
         raise;
   end Delete_Tree;

   procedure Release_Formatted_Copy
     (Temp_Dir : Ada.Strings.Unbounded.Unbounded_String)
   is
   begin
      Delete_Tree (Ada.Strings.Unbounded.To_String (Temp_Dir));
   end Release_Formatted_Copy;

   procedure Dump_Log (Path : String) is
      File : File_Type;
      Line : String (1 .. 512);
      Last : Natural;
   begin
      if not Ada.Directories.Exists (Path) then
         return;
      end if;
      Open (File, In_File, Path);
      while not End_Of_File (File) loop
         Get_Line (File, Line, Last);
         Put_Line (Standard_Error, Line (1 .. Last));
      end loop;
      Close (File);
   exception
      when others =>
         if Is_Open (File) then
            Close (File);
         end if;
   end Dump_Log;

   function Make_Temp_Directory return String is
      use Ada.Directories;
      Pid : constant String :=
        Number_Image (GNAT.OS_Lib.Pid_To_Integer (GNAT.OS_Lib.Current_Process_Id));
   begin
      Temp_Serial := Temp_Serial + 1;
      declare
         Name : constant String :=
           Compose
             (Temporary_Root,
              Temp_Prefix & Pid & "-" & Number_Image (Temp_Serial));
      begin
         Create_Directory (Name);
         return Name;
      end;
   end Make_Temp_Directory;

   procedure Format_Ada_Copy
     (Filename : String;
      Path     : out Ada.Strings.Unbounded.Unbounded_String;
      Temp_Dir : out Ada.Strings.Unbounded.Unbounded_String)
   is
      Exec : GNAT.OS_Lib.String_Access :=
        GNAT.OS_Lib.Locate_Exec_On_Path ("gnatformat");
   begin
      Path := Null_Unbounded_String;
      Temp_Dir := Null_Unbounded_String;

      if GNAT.OS_Lib."=" (Exec, null) then
         -- A warning plus the unformatted listing would still exit zero, so
         -- a caller that asked for formatting would not notice it was skipped.
         Put_Line
           (Standard_Error,
            "codemd: --gnatformat was requested but gnatformat is not on PATH");
         Put_Line
           (Standard_Error,
            "codemd: install it with utilities/install-gnatformat.sh");
         Put_Line
           (Standard_Error,
            "codemd: or: alr --non-interactive install gnatformat_bin");
         raise Format_Error;
      end if;

      declare
         Program : constant String := Exec.all;
         Dir     : constant String := Make_Temp_Directory;
         Dest    : constant String :=
           Dir & GNAT.Directory_Operations.Dir_Separator
           & Ada.Directories.Simple_Name (Filename);
         Log     : constant String :=
           Dir & GNAT.Directory_Operations.Dir_Separator & "gnatformat.out";
         Args    : GNAT.OS_Lib.Argument_List (1 .. 2);
         Spawned : Boolean;
         Code    : Integer;
      begin
         GNAT.OS_Lib.Free (Exec);

         if cli.Verbose then
            Put_Line (Standard_Error, "codemd: formatting " & Filename);
         end if;

         Ada.Directories.Copy_File (Filename, Dest);
         GNAT.OS_Lib.Set_Writable (Dest);

         -- --no-project: the copy is outside any project, and a .gpr in the
         -- current directory would otherwise be loaded and can fail the run.
         Args (1) := new String'("--no-project");
         Args (2) := new String'(Dest);
         GNAT.OS_Lib.Spawn
           (Program_Name => Program,
            Args         => Args,
            Output_File  => Log,
            Success      => Spawned,
            Return_Code  => Code,
            Err_To_Out   => True);
         GNAT.OS_Lib.Free (Args (1));
         GNAT.OS_Lib.Free (Args (2));

         if not Spawned or else Code /= 0 then
            Put_Line
              (Standard_Error, "codemd: gnatformat failed for " & Filename);
            if not Spawned then
               Put_Line
                 (Standard_Error, "codemd: could not execute gnatformat");
            else
               Put_Line
                 (Standard_Error,
                  "codemd: gnatformat exit status" & Integer'Image (Code));
            end if;
            Dump_Log (Log);
            Delete_Tree (Dir);
            raise Format_Error;
         end if;

         Path := To_Unbounded_String (Dest);
         Temp_Dir := To_Unbounded_String (Dir);
      exception
         when Format_Error =>
            raise;
         when others =>
            Delete_Tree (Dir);
            Put_Line
              (Standard_Error,
               "codemd: could not prepare a formatted copy of " & Filename);
            raise Format_Error;
      end;
   exception
      when Format_Error =>
         raise;
      when others =>
         if GNAT.OS_Lib."/=" (Exec, null) then
            GNAT.OS_Lib.Free (Exec);
         end if;
         Put_Line
           (Standard_Error,
            "codemd: could not prepare a formatted copy of " & Filename);
         raise Format_Error;
   end Format_Ada_Copy;

   function ZeroPrefixed (val : Integer; length : Integer := 4) return String
   is
      valimg : constant String := Integer'Image (val);
      pfx    : constant String (1 .. length) := (others => '0');
   begin
      return pfx (1 .. length - valimg'Length + 1) & valimg (2 .. valimg'Last);
   end ZeroPrefixed;

   procedure Emit_Line (lineno : Integer; line : String) is
   begin
      Put (ZeroPrefixed (lineno));
      Put (" | ");
      Put_Line (line);
   end Emit_Line;

   procedure Emit_Prolog
     (caption : GNAT.Strings.String_Access; inputfilename : String;
      ada_source : Boolean := False; start_from : Integer := 1) is
   begin
      Put ("**");
      if caption.all'Length /= 0 then
         Put ("Caption: ");
         Put (caption.all);
         Put (" ");
      end if;
      Put (inputfilename);
      Put ("**");
      New_Line;
      --Put_Line ("``` {style=""background-color: beige; color:steel-blue""}");
      if ada_source then
         Put ("```{.ada .bg-beige .numberLines startFrom=""");
         Put (Number_Image (start_from));
         Put_Line ("""}");
      else
         Put_Line ("```");
      end if;

   end Emit_Prolog;

   procedure Emit_Segment_Prolog (inputfilename : String) is
   begin
      Put_Line ("```");

      Put ("File : ");
      Put_Line (GNAT.Directory_Operations.Base_Name (inputfilename));
      New_Line;

   end Emit_Segment_Prolog;

   procedure Emit_Epilog is
   begin
      Put_Line ("```");
   end Emit_Epilog;

   procedure Extract
     (inputfilename : String;
      segment       : String := "*";
      caption       : GNAT.Strings.String_Access := null;
      content_path  : String := "")
   is
      inpfile    : File_Type;
      inpline    : String (1 .. 512);
      inplinelen : Natural;
      lineno     : Integer := 0;
      segspec    : Match_Array (0 .. 2);
      captspec   : Match_Array (0 .. 2);
      ada_source : Boolean := false;

      output_dir : GNAT.Strings.String_Access := cli.output_dir ;

      procedure Skip_Segment is
      begin
         while not End_Of_File (inpfile) loop
            Get_Line (inpfile, inpline, inplinelen);
            lineno := lineno + 1;
            if Match (endpat, inpline (1 .. inplinelen)) then
               return;
            end if;
         end loop;
      end Skip_Segment;

      procedure Skip_Section is
      begin
         while not End_Of_File (inpfile) loop
            Get_Line (inpfile, inpline, inplinelen);
            lineno := lineno + 1;
            if Match (skipendpat, inpline (1 .. inplinelen)) then
               return;
            end if;
         end loop;
      end Skip_Section;

      --codemd: begin segment=Segment caption=Process_Segment
      procedure Process_Segment is
         listfile : File_Type;
         segname : constant String := inpline (segspec (1).First .. segspec (1).Last) ;
         captoverride : gnat.Strings.String_Access := caption;
      begin
         Match (captionpat, inpline (segspec (1).Last.. inplinelen), captspec) ;
         if captspec (0) /= No_Match then
            --pragma Debug(Put_Line("Found caption " & inpline(captspec (1).First .. captspec (1).Last)));
            Put_Line("Found caption " & inpline(captspec (1).First .. captspec (1).Last));
            captoverride := new String'(inpline(captspec (1).First .. captspec (1).Last));
         end if ;

         if segment = "*" then
            Create( listfile , Out_File, output_dir.all &
                                         GNAT.Directory_Operations.Dir_Separator &
                                         segname &
                                         ".md");
            Set_Output(listfile);
         end if;

         if not ada_source then
            Emit_Segment_Prolog (Name (inpfile));
            while not End_Of_File (inpfile) loop
               Get_Line (inpfile, inpline, inplinelen);
               lineno := lineno + 1;
               if Match (endpat, inpline (1 .. inplinelen)) then
                  Emit_Epilog ;
                  if segment = "*" then
                     Close (listfile);
                     Set_Output (Standard_Output);
                  end if;
                  return;
               elsif Match (skippat, inpline (1 .. inplinelen)) then
                  New_Line;
                  Put_Line ("...skipped...");
                  Skip_Section;
                  New_Line;
               else
                  Emit_Line (lineno, inpline (1 .. inplinelen));
               end if;
            end loop;
         else
            -- Pandoc numbers every line in a fence from startFrom. A skip
            -- omits source lines, so the fence is closed and the next real
            -- line opens a new one at that line's number. The marker is its
            -- own unnumbered Ada fence; only the first fence has the listing id.
            declare
               Fence_Open : Boolean := False;
               Opened_Any : Boolean := False;
               Chunk      : Natural := 0;

               procedure Close_Ada_Fence is
               begin
                  if Fence_Open then
                     Emit_Epilog;
                     Fence_Open := False;
                  end if;
               end Close_Ada_Fence;

               procedure Open_Ada_Fence (Start_Line : Integer) is
               begin
                  Chunk := Chunk + 1;
                  Put ("```{.ada .bg-beige .numberLines startFrom=""");
                  Put (Number_Image (Start_Line));
                  Put ("""");
                  if Chunk = 1 then
                     Put (" #");
                     Put (Listing_Id (segname));
                     Put (" lst-cap=""");
                     Put (Segment_Caption (segname, captoverride));
                     Put ("""");
                  end if;
                  Put_Line ("}");
                  Fence_Open := True;
                  Opened_Any := True;
               end Open_Ada_Fence;
            begin
               Put ("File : ");
               Put_Line (GNAT.Directory_Operations.Base_Name (Name (inpfile)));
               New_Line;

               while not End_Of_File (inpfile) loop
                  Get_Line (inpfile, inpline, inplinelen);
                  lineno := lineno + 1;
                  if Match (endpat, inpline (1 .. inplinelen)) then
                     if not Opened_Any then
                        Open_Ada_Fence (lineno);
                     end if;
                     Close_Ada_Fence;
                     if segment = "*" then
                        Close (listfile);
                        Set_Output (Standard_Output);
                     end if;
                     return;
                  elsif Match (skippat, inpline (1 .. inplinelen)) then
                     declare
                        Was_Open : constant Boolean := Fence_Open;
                     begin
                        -- A markdown paragraph would let Quarto turn "--" into
                        -- an en dash. An unnumbered Ada fence keeps the comment
                        -- literal and out of the source line count.
                        Close_Ada_Fence;
                        if Was_Open then
                           New_Line;
                        end if;
                        Put_Line ("```{.ada .bg-beige}");
                        Put_Line (Ada_Skip_Marker);
                        Put_Line ("```");
                        Skip_Section;
                        New_Line;
                     end;
                  else
                     if not Fence_Open then
                        Open_Ada_Fence (lineno);
                     end if;
                     Put_Line (inpline (1 .. inplinelen));
                  end if;
               end loop;

               if Fence_Open then
                  Emit_Epilog;
               end if;
            end;
         end if;
      end Process_Segment;

      --codemd: end
   begin
      --codemd: begin segment=Process
      --Put_Line(inputfilename);
      if segment="*" then
         if cli.output_dir.all'Length = 0 then
            Put ("No output directory specified, using current directory");
            output_dir := new String'(GNAT.Directory_Operations.Get_Current_Dir);
            Put_Line ("Current directory is " & output_dir.all);
         end if;
      end if ;

      if Is_Ada_Source (inputfilename) then
         ada_source := True;
      else
         Put_Line ("File " & inputfilename & " is not an Ada source file");
      end if;
      if content_path'Length > 0 then
         Open (inpfile, In_File, content_path);
      else
         Open (inpfile, In_File, inputfilename);
      end if;

      while not End_Of_File (inpfile) loop
         Get_Line (inpfile, inpline, inplinelen);
         lineno := lineno + 1;
         --codemd: skipbegin

            Match (beginpat, inpline (1 .. inplinelen), segspec);
            if segspec (0) /= No_Match then
               if segment = inpline (segspec (1).First .. segspec (1).Last)
               or segment = "*"
               then
                  --Put_Line ("Segment " & inpline (segspec (1).First .. segspec (1).Last) & " processed");
                  Process_Segment;
               else
                  Skip_Segment;
                  --Put_Line ("Segment " & inpline (segspec (1).First .. segspec (1).Last) & " skipped");
               end if;
            end if;

         --codemd: skipend
      end loop;
      Close (inpfile);
      --codemd: end
   end Extract;

   procedure Extract
     (inputfilename : String;
      lineno_from   : Integer;
      linecount     : Integer;
      caption       : GNAT.Strings.String_Access := null;
      content_path  : String := "")
   is

      inpfile    : File_Type;
      inpline    : String (1 .. 512);
      inplinelen : Natural;
      lineno     : Integer := 0;
      count      : Integer := 0;
      ada_source : constant Boolean := Is_Ada_Source (inputfilename);

   begin
      if content_path'Length > 0 then
         Open (inpfile, In_File, content_path);
      else
         Open (inpfile, In_File, inputfilename);
      end if;
      if ada_source then
         Emit_Prolog
           (caption, "Reference : " & inputfilename,
            ada_source => True,
            start_from => Integer'Max (lineno_from, 1));
      else
         Emit_Prolog (caption, "Reference : " & inputfilename);
      end if;
      while not End_Of_File (inpfile) loop
         Get_Line (inpfile, inpline, inplinelen);
         lineno := lineno + 1;
         if lineno >= lineno_from then
            if ada_source then
               Put_Line (inpline (1 .. inplinelen));
            else
               Emit_Line (lineno, inpline (1 .. inplinelen));
            end if;
            count := count + 1;
            if count >= linecount then
               exit;
            end if;
         end if;
      end loop;
      Close (inpfile);
      Emit_Epilog;
   end Extract;

   function Get_Line
     (str : in out Ada.Strings.Unbounded.Unbounded_String) return String
   is
      strstr : constant String := To_String (str);
      ptr    : Integer := 1;
      eolptr : Integer;
   begin
      while ptr <= strstr'Last loop
         if Is_Line_Terminator (strstr (ptr)) then
            exit;
         end if;
         ptr := ptr + 1;
      end loop;
      if ptr > strstr'Last then
         str := Null_Unbounded_String;
         return strstr;
      end if;
      eolptr := ptr - 1;
      while ptr <= strstr'Last loop
         if not Is_Line_Terminator (strstr (ptr)) then
            str := To_Unbounded_String (strstr (ptr .. strstr'last));
            return strstr (1 .. eolptr);
         end if;
         ptr := ptr + 1;
      end loop;
      str := Null_Unbounded_String;
      return strstr (1 .. eolptr);

   end Get_Line;

   procedure Execute
     (command : String; lineno_from : Integer := 0; linecount : Integer := 0)
   is

      argidx    : Integer;
      arglist   : Argument_List_Access;
      cmdStatus : aliased Integer;
   begin
      argidx := Index (command, " ");
      if argidx = 0 then
         argidx := command'Last + 1;
         arglist := Argument_String_To_List ("");
      else
         arglist :=
           Argument_String_To_List (command (argidx + 1 .. command'last));
      end if;

      declare
         result : Unbounded_String :=
           To_Unbounded_String
             (GNAT.Expect.Get_Command_Output
                (command (command'First .. argidx - 1),
                 arglist.all,
                 "",
                 cmdstatus'access));
         lineno : Integer := 0;
         showed : Integer := 0;
      begin
         Emit_Prolog (cli.caption, "Command : " & command);
         loop
            lineno := lineno + 1;
            if linecount > 0 then
               if lineno >= lineno_from then
                  Emit_Line (lineno, Get_Line (result));
                  showed := showed + 1;
                  if showed > linecount then
                     exit;
                  end if;
               end if;
            else
               Emit_Line (lineno, Get_Line (result));
            end if;
            if Length (result) < 1 then
               exit;
            end if;
         end loop;
         Emit_Epilog;
      end;
   end Execute;

end impl;
