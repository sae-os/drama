with Ada.Containers.Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Blocks;

package Spans is
   type Kind is (Markup, Literal, Anchor, Link, Image);
   type Span is record
      Form : Kind;
      Line : Positive;
      Value, Label : Unbounded_String;
   end record;
   package Lists is new Ada.Containers.Vectors (Positive, Span);
   function Is_Heading (Node : Span) return Boolean is
     (Node.Form = Anchor and then Node.Label /= "aside");
   function Parse (Document : Blocks.Tokens.Vector) return Lists.Vector;

   type URL_Kind is (Local, External, Unsafe);
   function Classify (URL : String) return URL_Kind;
   function Destination (Source, URL : String) return String;
end Spans;
