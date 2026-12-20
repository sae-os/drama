with Ada.Containers.Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Chapters is
   type Kind is (Part, Draft, Chapter);
   type Item is record
      Form : Kind;
      Depth : Natural;
      Line : Positive;
      Label, Source, Page : Unbounded_String;
   end record;
   package Lists is new Ada.Containers.Vectors (Positive, Item);

   type Location is record
      Trail : Lists.Vector;
      Previous, Following : Unbounded_String;
   end record;
   --  Visit each summary item in order, including parts and drafts.
   procedure Advance (Contents : Lists.Vector; Index : Positive; State : in out Location);

   function Read
     (Root : String;
      Missing : access procedure (Line : Positive; Path : String) := null)
      return Lists.Vector;
   function Page_Name (Source : String) return String;
   function Relative (From_Page, Target : String) return String;
   function Resolve (Source, Link : String) return String;
end Chapters;
