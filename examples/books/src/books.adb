with Ada.Command_Line;

with cmdtree;          use cmdtree;
with cmdtree.commands; use cmdtree.commands;
with cmdtree.flags;    use cmdtree.flags;

with Books_Download; use Books_Download;
with Books_Search;   use Books_Search;

--  books: search for books by author and title, then download a cover and
--  the text of a saved result.
--
--  books search --author NAME --title TITLE [--limit N] [--save-json FILE]
--  books download [--pick N] [--from FILE] [--cover] [--text] [--out DIR]
--                 [--force]

procedure Books is

   Root : constant Command_Access :=
     Create ("books", "Search and download books by author and title");
   Search : constant Command_Access :=
     Create ("search", "Search Open Library and save the results",
             Run_Search'Access);
   Download : constant Command_Access :=
     Create ("download", "Download a cover and text from a saved search",
             Run_Download'Access);

begin
   Set_Version (Root, "0.1.0");
   Set_Long (Root,
             "books searches Open Library by author and title and saves the "
             & "results. books download reads that saved search, so it does "
             & "not search again.");

   Add_Command (Root, Search);
   Add_Flag_String (Search, "author", Help => "Author name");
   Add_Flag_String (Search, "title", Help => "Book title");
   Add_Flag_Integer (Search, "limit", Default => Default_Limit,
                     Help => "Maximum number of results");
   Add_Flag_String (Search, "save-json",
                    Help => "Saved search file (default books-search.json)");
   Require_Args (Search, 0, 0);

   Add_Command (Root, Download);
   Add_Flag_Integer (Download, "pick", Default => 1,
                     Help => "Result number from the saved search");
   Add_Flag_String (Download, "from",
                    Help => "Saved search file (default books-search.json)");
   Add_Flag_Bool (Download, "cover", Help => "Download the cover");
   Add_Flag_Bool (Download, "text", Help => "Download the text");
   Add_Flag_String (Download, "out",
                    Help => "Output directory (default ./downloads)");
   Add_Flag_Bool (Download, "force", Help => "Overwrite existing files");
   Require_Args (Download, 0, 0);

   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Execute (Root)));
end Books;
