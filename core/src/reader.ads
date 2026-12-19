with Chapters;
with Documents;

package Reader is
   procedure Write (Root : String; Contents : Chapters.Lists.Vector; Book : Documents.Pages.Map);
end Reader;
