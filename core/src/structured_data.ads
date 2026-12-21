with Ada.Text_IO;
with Chapters;
with Includes;
with Settings;

package Structured_Data is
   procedure Write
     (Output : Ada.Text_IO.File_Type; Config : Settings.Config; Page : Includes.Metadata;
      Label, URL, Description, Author, Image : String; Position : Chapters.Location;
      Show_Trail : Boolean);
end Structured_Data;
