with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

with cmdtree; use cmdtree;

package Books_Search is

   Default_Save : constant String := "books-search.json";
   Default_Limit : constant := 10;

   type Book is record
      Title      : Unbounded_String;
      Authors    : Unbounded_String;
      Year       : Unbounded_String;  --  "" when unknown
      Key        : Unbounded_String;
      Cover_Id   : Long_Long_Integer := 0;  --  0 when no cover
      Gutenberg  : Unbounded_String;  --  first Gutenberg id, "" when none
      IA         : Unbounded_String;  --  first Internet Archive id, "" when none
      Has_Full   : Boolean := False;
   end record;

   package Book_Vectors is new Ada.Containers.Indefinite_Vectors
     (Positive, Book);
   subtype Book_List is Book_Vectors.Vector;

   function Text_Available (B : Book) return Boolean is
     (Length (B.Gutenberg) > 0 or else Length (B.IA) > 0);

   procedure Parse_Docs
     (Response : String;
      Books    : out Book_List;
      Ok       : out Boolean;
      Error    : out Unbounded_String);
   --  Read the docs array of a raw Open Library search response.

   procedure Print_List (Books : Book_List);

   procedure Run_Search (Self : in out Command; Status : out Exit_Code);

end Books_Search;
