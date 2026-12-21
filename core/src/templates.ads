with Ada.Strings.Unbounded;
with Ada.Containers.Vectors;

package Templates is
   type Slot is (Literal, Title, Assets, Header, Navigation, Article, Breadcrumbs, Outline, Tools, Appearance, Metadata, Head_Metadata, Language, Footer);
   type Fragment is record
      Kind : Slot;
      Text : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   package Lists is new Ada.Containers.Vectors (Positive, Fragment);
   function Load (Directory : String; Wiki, Show_Footer, Show_Metadata : Boolean) return Lists.Vector;
end Templates;
