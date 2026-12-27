with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Streams;
with Ada.Streams.Stream_IO;

with Util.Http.Clients;
with Util.Http.Clients.Curl;

package body Books_HTTP is

   use Ada.Strings.Unbounded;

   Registered : Boolean := False;

   procedure Ensure_Registered is
   begin
      if not Registered then
         Util.Http.Clients.Curl.Register;
         Registered := True;
      end if;
   end Ensure_Registered;

   procedure Set_Reason (Status : in out Result; Text : String) is
      N : constant Natural := Natural'Min (Text'Length, Status.Message'Length);
   begin
      Status.Message (1 .. N) := Text (Text'First .. Text'First + N - 1);
      Status.Length := N;
   end Set_Reason;

   function Is_Redirect (Code : Natural) return Boolean is
     (Code in 301 | 302 | 303 | 307 | 308);

   function Origin (URL : String) return String is
      --  "https://host" of URL.
      Start : Natural := URL'First;
   begin
      for I in URL'Range loop
         if I > URL'First and then URL (I) = '/' and then URL (I - 1) = '/' then
            Start := I + 1;
            exit;
         end if;
      end loop;
      for I in Start .. URL'Last loop
         if URL (I) = '/' then
            return URL (URL'First .. I - 1);
         end if;
      end loop;
      return URL;
   end Origin;

   function Directory_Of (URL : String) return String is
   begin
      for I in reverse URL'Range loop
         if URL (I) = '/' then
            return URL (URL'First .. I);
         end if;
      end loop;
      return URL & "/";
   end Directory_Of;

   function Resolve (Current : String; Location : String) return String is
   begin
      if Location'Length >= 7
        and then (Location (Location'First .. Location'First + 6) = "http://"
                  or else Location (Location'First .. Location'First + 6) = "https:/")
      then
         return Location;
      elsif Location'Length >= 2
        and then Location (Location'First .. Location'First + 1) = "//"
      then
         declare
            O : constant String := Origin (Current);
         begin
            return O (O'First .. O'First + 5) & Location;
         end;
      elsif Location'Length >= 1 and then Location (Location'First) = '/' then
         return Origin (Current) & Location;
      else
         return Directory_Of (Current) & Location;
      end if;
   end Resolve;

   ---------
   -- Get --
   ---------

   procedure Get
     (URL    : String;
      Content   : out Unbounded_String;
      Status : out Result)
   is
      Current : Unbounded_String := To_Unbounded_String (URL);
   begin
      Ensure_Registered;
      Content := Null_Unbounded_String;
      Status := (others => <>);

      for Hop in 1 .. 10 loop
         declare
            Http  : Util.Http.Clients.Client;
            Reply : Util.Http.Clients.Response;
         begin
            Http.Set_Header ("User-Agent", "toolkit-books/0.1");
            Http.Set_Timeout (60.0);
            Http.Get (To_String (Current), Reply);
            Status.Ok := True;
            Status.Status := Reply.Get_Status;
            if Is_Redirect (Status.Status)
              and then Reply.Contains_Header ("Location")
            then
               Current := To_Unbounded_String
                 (Resolve (To_String (Current), Reply.Get_Header ("Location")));
            else
               Content := To_Unbounded_String (Reply.Get_Body);
               return;
            end if;
         end;
      end loop;
      Status.Ok := False;
      Set_Reason (Status, "too many redirects");
   exception
      when E : others =>
         Status.Ok := False;
         Status.Status := 0;
         Set_Reason (Status, Ada.Exceptions.Exception_Message (E));
   end Get;

   -----------------
   -- Get_To_File --
   -----------------

   procedure Get_To_File
     (URL    : String;
      Path   : String;
      Status : out Result)
   is
      Content : Unbounded_String;
   begin
      Get (URL, Content, Status);
      if not Status.Ok or else Status.Status /= 200 then
         return;
      end if;
      declare
         use Ada.Streams;
         File : Stream_IO.File_Type;
         Data : Stream_Element_Array (1 .. Stream_Element_Offset (Length (Content)));
         Text : constant String := To_String (Content);
      begin
         for I in Text'Range loop
            Data (Stream_Element_Offset (I - Text'First + 1)) :=
              Stream_Element (Character'Pos (Text (I)));
         end loop;
         Stream_IO.Create (File, Stream_IO.Out_File, Path);
         Stream_IO.Write (File, Data);
         Stream_IO.Close (File);
      end;
   exception
      when E : others =>
         Status.Ok := False;
         Set_Reason (Status, "cannot write " & Path & ": "
                     & Ada.Exceptions.Exception_Message (E));
         if Ada.Directories.Exists (Path) then
            null;
         end if;
   end Get_To_File;

   ----------
   -- Base --
   ----------

   function Base (Variable : String; Default : String) return String is
   begin
      if Ada.Environment_Variables.Exists (Variable)
        and then Ada.Environment_Variables.Value (Variable) /= ""
      then
         declare
            V : constant String := Ada.Environment_Variables.Value (Variable);
         begin
            if V (V'Last) = '/' then
               return V (V'First .. V'Last - 1);
            end if;
            return V;
         end;
      end if;
      return Default;
   end Base;

end Books_HTTP;
