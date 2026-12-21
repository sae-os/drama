with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Includes is
   type Metadata is record
      Status, Updated, Published, Description, Author, Social_Title,
      Image, Image_Alt, Robots, Page_Type : Unbounded_String;
   end record;

   function Read_Metadata (Root, Chapter : String) return Metadata;

   -- Expand directives in a chapter, keeping diagnostics on the directive line.
   procedure Read
     (Root, Chapter : String;
      Consume : access procedure (Text : String; Line : Positive));
end Includes;
