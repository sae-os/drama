with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Chapters;
with Includes;
with Settings;
with Spans;

package Metadata is
   function Title (Config : Settings.Config; Label : String) return String;
   function Public_Page (Config : Settings.Config; Page : Includes.Metadata) return Boolean;
   function Canonical (Config : Settings.Config; Path : String; First : Boolean) return String;
   procedure Check_Assets (Config : Settings.Config; Contents : Chapters.Lists.Vector);
   procedure Write
     (Output : Ada.Text_IO.File_Type; Config : Settings.Config; Current : Chapters.Item;
      Page : Includes.Metadata; Number : Natural; Document : Spans.Lists.Vector;
      Position : Chapters.Location; Show_Trail : Boolean);
end Metadata;
