with Ada.Strings.Unbounded;

--  HTTPS GET for the books example, on top of the utilada_curl Alire crate.
--
--  utilada_curl does not follow redirects, and the cover, Gutenberg, and
--  Internet Archive URLs all answer with a redirect, so Get follows them.

package Books_HTTP is

   type Result is record
      Ok      : Boolean := False;
      --  True when a response was received (any HTTP status).
      Status  : Natural := 0;
      --  HTTP status of the final response.
      Message : String (1 .. 200) := [others => ' '];
      Length  : Natural := 0;
      --  Used length of Message when Ok is False: the reason.
   end record;

   function Reason (R : Result) return String is
     (R.Message (1 .. R.Length));

   procedure Get
     (URL    : String;
      Content   : out Ada.Strings.Unbounded.Unbounded_String;
      Status : out Result);
   --  GET URL and follow up to 10 redirects. Content holds the response bytes.

   procedure Get_To_File
     (URL    : String;
      Path   : String;
      Status : out Result);
   --  GET URL and write the response bytes to Path when the final status is
   --  200. Path is not written otherwise.

   function Base (Variable : String; Default : String) return String;
   --  Default, or the value of environment variable Variable when it is set
   --  and not empty. Used by the offline tests to point at a local server.

end Books_HTTP;
