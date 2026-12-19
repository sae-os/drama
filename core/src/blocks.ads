with Ada.Containers.Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Blocks is
   type Kind is (Markup, Literal, Prose, Heading);
   type Token is record
      Form : Kind;
      Line : Positive;
      Value : Unbounded_String;
   end record;
   package Tokens is new Ada.Containers.Vectors (Positive, Token);
   function Read (Root, Chapter : String) return Tokens.Vector;
end Blocks;
