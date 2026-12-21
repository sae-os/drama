with Ada.Characters.Handling;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;
with Markdown;
with Web_Links;

package body Metadata is
   use Settings;
   use type Spans.Kind;

   function Title (Config : Settings.Config; Label : String) return String is
      Pattern : constant String := To_String (Config.Head (Title_Template));
      Result : Unbounded_String;
      I : Positive := 1;
   begin
      while I <= Pattern'Last loop
         if I + 5 <= Pattern'Last and then Pattern (I .. I + 5) = "{page}" then
            Append (Result, Label);
            I := I + 6;
         elsif I + 5 <= Pattern'Last and then Pattern (I .. I + 5) = "{book}" then
            Append (Result, Config.Title);
            I := I + 6;
         elsif Pattern (I) in '{' | '}' then
            raise Data_Error with "unknown title-template placeholder";
         else
            Append (Result, Pattern (I));
            I := I + 1;
         end if;
      end loop;
      return To_String (Result);
   end Title;

   function Prefer (Local, Fallback : Unbounded_String) return String is
     (To_String (if Local /= "" then Local else Fallback));

   function Directives (Config : Settings.Config; Page : Includes.Metadata) return String is
     (if Page.Status = "draft" then "noindex" else Prefer (Page.Robots, Config.Head (Robots)));

   function Public_Page (Config : Settings.Config; Page : Includes.Metadata) return Boolean is
      Rules : constant String := Ada.Characters.Handling.To_Lower (Directives (Config, Page));
   begin
      return Index (Rules, "noindex") = 0 and Index (Rules, "none") = 0;
   end Public_Page;

   function Canonical (Config : Settings.Config; Path : String; First : Boolean) return String is
     (To_String (Config.Head (Base_URL)) & (if First then "" else Web_Links.Encode (Path)));

   function Summary (Document : Spans.Lists.Vector) return String is
      Active : Boolean := False;
      Result : Unbounded_String;
   begin
      for Node of Document loop
         if Node.Form = Spans.Markup then
            if Node.Value = "<p>" then
               if Result /= "" then
                  Append (Result, ' ');
               end if;
               Active := True;
            elsif Active and then (Node.Value = " " or Node.Value = "<br>") then
               Append (Result, ' ');
            elsif Active and then Index (Node.Value, "</p>") > 0 then
               exit when Length (Result) >= 24;
               Active := False;
            end if;
         elsif Active then
            if Node.Form = Spans.Literal then
               Append (Result, Node.Value);
            elsif Node.Form = Spans.Link then
               Append (Result, Node.Label);
            end if;
         end if;
      end loop;
      for I in 1 .. Length (Result) loop
         if Element (Result, I) < ' ' then
            Replace_Element (Result, I, ' ');
         end if;
      end loop;
      if Length (Result) > 240 then
         declare
            I : Positive := 241;
         begin
            while Character'Pos (Element (Result, I)) in 128 .. 191 loop
               I := I - 1;
            end loop;
            Delete (Result, I, Length (Result));
            Append (Result, "...");
         end;
      end if;
      return Trim (To_String (Result));
   end Summary;

   procedure Write
     (Output : Ada.Text_IO.File_Type; Config : Settings.Config; Current : Chapters.Item;
      Page : Includes.Metadata; Number : Natural; Document : Spans.Lists.Vector;
      Position : Chapters.Location; Show_Trail : Boolean)
   is
      use type Spans.Kind;
      function Get (F : Settings.Field) return String is (To_String (Config.Head (F)));
      URL : constant String := Canonical (Config, To_String (Current.Page), Number = 1);
      Byline : constant String := Prefer (Page.Author, Config.Head (Author));
      Desc : Unbounded_String := Page.Description;
      procedure Escaped (Value : String) is
      begin
         for C of Value loop
            Put (Output, Markdown.Escape (C));
         end loop;
      end Escaped;
      procedure Tag (Key, Value : String; Attribute : String := "name") is
      begin
         if Value /= "" then
            Put (Output, "<meta " & Attribute & "=""" & Key & """ content=""");
            Escaped (Value);
            Put_Line (Output, """>");
         end if;
      end Tag;
   begin
      if (for all V of Config.Head => V = "") then
         return;
      elsif Number = 0 then
         Tag ("robots", "noindex");
         return;
      end if;
      if Desc = "" then
         Desc := To_Unbounded_String (Summary (Document));
      end if;
      Tag ("description", Prefer (Desc, Config.Head (Description)));
      Tag ("author", Byline);
      Tag ("theme-color", Get (Theme_Color));
      Tag ("robots", Directives (Config, Page));
      if Get (Base_URL) /= "" then
         Put (Output, "<link rel=""canonical"" href=""");
         Escaped (URL);
         Put_Line (Output, """>");
      end if;
   end Write;
end Metadata;
