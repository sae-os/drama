with Ada.Text_IO; use Ada.Text_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Includes;
with Markdown;
with Metadata;

package body Discovery is
   procedure Write (Config : Settings.Config; Contents : Chapters.Lists.Vector) is
      use type Chapters.Kind;
      Root : constant String := To_String (Config.Output) & "/";
      Base : constant String := To_String (Config.Head (Settings.Base_URL));
      Map : constant Boolean := Config.Head (Settings.Sitemap) = "on";
      File : File_Type;
      First : Boolean := True;
   begin
      if Config.Head (Settings.Robots_Txt) = "on" then
         Create (File, Out_File, Root & "robots.txt");
         Put_Line (File, "User-agent: *");
         Put_Line (File, "Allow: /");
         if Map then
            Put_Line (File, "Sitemap: " & Base & "sitemap.xml");
         end if;
         Close (File);
      end if;
      if not Map then
         return;
      end if;
      Create (File, Out_File, Root & "sitemap.xml");
      Put_Line (File, "<?xml version=""1.0"" encoding=""UTF-8""?>");
      Put_Line (File, "<urlset xmlns=""http://www.sitemaps.org/schemas/sitemap/0.9"">");
      for Item of Contents loop
         if Item.Form = Chapters.Chapter then
            declare
               Page : constant Includes.Metadata :=
                 Includes.Read_Metadata (To_String (Config.Source), To_String (Item.Source));
               URL : constant String := Metadata.Canonical (Config, To_String (Item.Page), First);
            begin
               First := False;
               if Metadata.Public_Page (Config, Page) then
                  Put (File, "<url><loc>");
                  for C of URL loop
                     Put (File, Markdown.Escape (C));
                  end loop;
                  Put (File, "</loc>");
                  if Page.Updated /= "" then
                     Put (File, "<lastmod>" & To_String (Page.Updated) & "</lastmod>");
                  end if;
                  Put_Line (File, "</url>");
               end if;
            end;
         end if;
      end loop;
      Put_Line (File, "</urlset>");
      Close (File);
   end Write;
end Discovery;
