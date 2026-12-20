with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with Spans;
with Theme;

package body Reader is
   procedure Write (Root : String; Contents : Chapters.Lists.Vector; Book : Documents.Pages.Map) is
      use type Chapters.Kind;
      use type Spans.Kind;
      File : File_Type;
      Prefix : constant String := Root & "/_drama/";

      Math, Diagram : Boolean := False;

      procedure Assets is
         use Ada.Directories;
         Base : constant String := Theme.Extensions & "/";
         procedure Copy (Name : String) is
         begin
            Copy_File (Base & Name, Prefix & Name);
         end Copy;
         procedure Font (Item : Directory_Entry_Type) is
         begin
            Copy ("fonts/" & Simple_Name (Item));
         end Font;
      begin
         if Math then
            Copy ("katex.min.js");
            Copy ("katex.min.css");
            Copy ("katex.LICENSE");
            Create_Directory (Prefix & "fonts");
            Search (Base & "fonts", "*", (Ordinary_File => True, others => False), Font'Access);
         end if;
         if Diagram then
            Copy ("mermaid.min.js");
            Copy ("mermaid.LICENSE");
         end if;
      end Assets;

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

      type Section is record
         Id : Unbounded_String;
         First, Last : Natural;
      end record;
      package Sections is new Ada.Containers.Vectors (Positive, Section);

      procedure Write_Text (Document : Spans.Lists.Vector) is
         Outline : Sections.Vector;
         Offset : Natural := 0;
         Closing : Unbounded_String;

         procedure Add (Value : String) is
         begin
            Escape (Value);
            -- JavaScript slices UTF-16 units. Count UTF-8 leading bytes,
            -- with two units for characters outside the basic plane.
            for C of Value loop
               case Character'Pos (C) is
                  when 128 .. 191 => null;
                  when 240 .. 255 => Offset := Offset + 2;
                  when others => Offset := Offset + 1;
               end case;
            end loop;
         end Add;
      begin
         for Part of Document loop
            case Part.Form is
               when Spans.Literal => Add (To_String (Part.Value));
               when Spans.Link | Spans.Image => Add (To_String (Part.Label));
               when Spans.Anchor =>
                  Add (" ");
                  if Spans.Is_Heading (Part) then
                     Closing := "</" & Part.Label & ">" & ASCII.LF;
                     Outline.Append (Section'(Part.Value, Offset, Offset));
                  end if;
               when Spans.Markup =>
                  Math := Math or else Index (Part.Value, "class=""math") /= 0;
                  Diagram := Diagram or else Part.Value = "<pre class=""diagram""><code>";
                  if Closing /= "" and then Part.Value = Closing then
                     Outline (Outline.Last_Index).Last := Offset;
                     Closing := Null_Unbounded_String;
                  end if;
                  if Closing = "" then
                     Add (" ");
                  end if;
            end case;
         end loop;
         Put (File, """,[1");
         for Item of Outline loop
            Put (File, ",[""");
            Escape (To_String (Item.Id));
            Put (File, """," & Item.First'Image & "," & Item.Last'Image & "]");
         end loop;
         Put_Line (File, "]],");
      end Write_Text;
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
            Write_Text (Book (To_String (Node.Page)));
         end if;
      end loop;
      Put_Line (File, "];");
      Close (File);
      Assets;
   end Write;
end Reader;
