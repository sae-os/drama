with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with Web_Links;

package body Structured_Data is
   --  JSON strings embedded in HTML must also survive the script end token.
   function Quote (Value : String) return String is
      Hex : constant String := "0123456789abcdef";
      Result : Unbounded_String := To_Unbounded_String ("""");
   begin
      for C of Value loop
         if C in '"' | '\' then
            Append (Result, '\' & C);
         elsif C < ' ' or C = '<' then
            Append (Result, "\u00" & Hex (Character'Pos (C) / 16 + 1)
                    & Hex (Character'Pos (C) mod 16 + 1));
         else
            Append (Result, C);
         end if;
      end loop;
      Append (Result, '"');
      return To_String (Result);
   end Quote;

   procedure Write
     (Output : Ada.Text_IO.File_Type; Config : Settings.Config; Page : Includes.Metadata;
      Label, URL, Description, Author, Image : String; Position : Chapters.Location;
      Show_Trail : Boolean)
   is
      Base : constant String := To_String (Config.Head (Settings.Base_URL));
      Site : constant String := Quote (Base & "#website");
      Article : constant Boolean := Page.Page_Type = "article";
      procedure Emit (S : String) is
      begin
         Put (Output, S);
      end Emit;
      procedure Pair (Key, Value : String) is
      begin
         if Value /= "" then
            Emit ("," & Quote (Key) & ":" & Quote (Value));
         end if;
      end Pair;
      Count : Natural := 0;
      procedure Crumb (Name, Link : String) is
      begin
         if Count > 0 then
            Emit (",");
         end if;
         Count := Count + 1;
         Emit ("{""@type"":""ListItem"",""position"":" & Count'Image);
         Pair ("name", Name);
         Pair ("item", Link);
         Emit ("}");
      end Crumb;
   begin
      Emit ("<script type=""application/ld+json"">");
      Emit ("{""@context"":""https://schema.org"",""@graph"":[");
      Emit ("{""@type"":""WebSite"",""@id"":" & Site);
      Pair ("name", To_String (Config.Title));
      Pair ("url", Base);
      Emit ("},{""@type"":" & Quote (if Article then "TechArticle" else "WebPage"));
      Pair ("@id", URL & "#page");
      Pair ("url", URL);
      Pair ("name", Label);
      Pair ("description", Description);
      Pair ("inLanguage", To_String (Config.Head (Settings.Language)));
      Pair ("image", Image);
      if Author /= "" then
         Emit (",""author"":{""name"":" & Quote (Author));
         Pair ("@type", To_String (Config.Head (Settings.Author_Type)));
         Emit ("}");
      end if;
      if Article then
         Pair ("headline", Label);
         Pair ("datePublished", To_String (Page.Published));
         Pair ("dateModified", To_String (Page.Updated));
      end if;
      Emit (",""isPartOf"":{""@id"":" & Site & "}}");
      if Show_Trail and then URL /= Base and then not Position.Trail.Is_Empty then
         Emit (",{""@type"":""BreadcrumbList"",""itemListElement"":[");
         Crumb (To_String (Config.Title), Base);
         for Node of Position.Trail loop
            if Node.Page /= "" then
               Crumb (To_String (Node.Label), Base & Web_Links.Encode (To_String (Node.Page)));
            end if;
         end loop;
         Emit ("]}");
      end if;
      Put_Line (Output, "]}</script>");
   end Write;
end Structured_Data;
