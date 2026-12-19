with Ada.Containers.Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Blocks is
   type Kind is (Markup, Literal, Prose, Heading, Footnote, Reference_Definition);
   type Token is record
      Form : Kind;
      Line : Positive;
      Value : Unbounded_String;
   end record;
   package Tokens is new Ada.Containers.Vectors (Positive, Token);
   function Read
     (Root, Chapter : String;
      On_Test : access procedure (Name : String; Line : Positive; Script : String) := null)
      return Tokens.Vector;
end Blocks;
