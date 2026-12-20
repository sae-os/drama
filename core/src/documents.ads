with Ada.Containers.Indefinite_Ordered_Maps;
with Chapters;
with Spans;

package Documents is
   package Pages is new Ada.Containers.Indefinite_Ordered_Maps
     (String, Spans.Lists.Vector, "=" => Spans.Lists."=");

   function Load (Root : String; Contents : Chapters.Lists.Vector) return Pages.Map;
   procedure Check (Root : String; Not_Found : String := "");
end Documents;
