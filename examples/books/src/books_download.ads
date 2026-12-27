with cmdtree; use cmdtree;

package Books_Download is

   procedure Run_Download (Self : in out Command; Status : out Exit_Code);
   --  books download [--pick N] [--from FILE] [--cover] [--text] [--out DIR]
   --  [--force]. Reads the saved search; never calls the search API.

end Books_Download;
