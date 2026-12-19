with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with Spans;
with Theme;

package body Reader is
   procedure Write (Root : String; Contents : Chapters.Lists.Vector; Book : Documents.Pages.Map) is
      use type Chapters.Kind;
      File : File_Type;
      Prefix : constant String := Root & "/_drama/";

      procedure Escape (Text : String) is
      begin
         for C of Text loop
            if C < ' ' then
               Put (File, ' ');
            else
               if C in '"' | '\' then
                  Put (File, '\');
               end if;
               Put (File, C);
            end if;
         end loop;
      end Escape;
   begin
      Ada.Directories.Create_Directory (Root & "/_drama");
      Create (File, Out_File, Prefix & "reader.css");
      Put (File, Theme.CSS);
      Close (File);
      Create (File, Out_File, Prefix & "reader.js");
      Put (File, Theme.JS);
      Close (File);
      -- A script file works from file:// without a fetch or network access.
      Create (File, Out_File, Prefix & "index.js");
      Put_Line (File, "window.dramaIndex = [");
      for Node of Contents loop
         if Node.Form = Chapters.Chapter then
            Put (File, "[""");
            Escape (To_String (Node.Label));
            Put (File, """,""");
            Escape (To_String (Node.Page));
            Put (File, """,""");
            for Part of Book (To_String (Node.Page)) loop
               case Part.Form is
                  when Spans.Literal => Escape (To_String (Part.Value));
                  when Spans.Link | Spans.Image => Escape (To_String (Part.Label));
                  when Spans.Markup | Spans.Anchor => Put (File, ' ');
               end case;
            end loop;
            Put_Line (File, """],");
         end if;
      end loop;
      Put_Line (File, "];");
      Close (File);
   end Write;
end Reader;
