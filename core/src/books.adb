with Discovery;
with Metadata;
with Ada.Containers.Vectors;
with Web_Links;
with Templates;
with Reader;
with Spans;
with Blocks;
with Documents;
with Includes;
with Publication;
with Chapters; use Chapters;
with Settings;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Markdown;
with Ada.Strings.Fixed;
with Ada.Directories;
with Ada.Text_IO;
with GNAT.OS_Lib;

package body Books is
   use type Templates.Slot;
   LF : constant Character := ASCII.LF;

   procedure Seed (Path, Content : String) is
      use GNAT.OS_Lib;
      File : File_Descriptor;
      Written : Integer;
      Closed : Boolean;
   begin
      if Is_Regular_File (Path) then
         return;
      end if;
      File := Create_New_File (Path, Binary);
      if File = Invalid_FD then
         raise Ada.Text_IO.Use_Error with "cannot create " & Path;
      end if;
      Written := Write (File, Content'Address, Content'Length);
      Close (File, Closed);
      if Written /= Content'Length or else not Closed then
         raise Ada.Text_IO.Device_Error with "cannot write " & Path;
      end if;
   end Seed;

   procedure Initialize is
   begin
      if GNAT.OS_Lib.Is_Symbolic_Link ("src") then
         raise Ada.Text_IO.Use_Error with "src is a symbolic link";
      end if;
      Ada.Directories.Create_Path ("src");
      Seed ("book.toml", "[book]" & LF & "title = ""My Book""" & LF
            & "src = ""src""" & LF);
      Seed ("src/SUMMARY.md", "# Summary" & LF & LF
            & "- [Introduction](introduction.md)" & LF);
      Seed ("src/introduction.md", "# Introduction" & LF & LF
            & "Welcome to your book." & LF);
   end Initialize;

   type Heading is record
      Depth : Positive;
      Number : Unbounded_String;
   end record;
   package Heading_Lists is new Ada.Containers.Vectors (Positive, Heading);

   function Hierarchy (Document : Spans.Lists.Vector) return Heading_Lists.Vector is
      Result : Heading_Lists.Vector;
      Levels, Counts : array (1 .. 6) of Natural := (others => 0);
      Depth : Natural := 0;
   begin
      for Node of Document loop
         if Spans.Is_Heading (Node) then
            declare
               Level : constant Positive := Positive'Value (Slice (Node.Label, 2, 2));
               Number : Unbounded_String;
            begin
               --  Skipped levels never introduce empty sections.
               while Depth > 0 and then Levels (Depth) >= Level loop
                  Depth := Depth - 1;
               end loop;
               Depth := Depth + 1;
               Levels (Depth) := Level;
               Counts (Depth) := Counts (Depth) + 1;
               Counts (Depth + 1 .. 6) := (others => 0);
               for I in 1 .. Depth loop
                  if I > 1 then
                     Append (Number, ".");
                  end if;
                  Append (Number, Settings.Trim (Counts (I)'Image));
               end loop;
               Result.Append (Heading'(Depth, Number));
            end;
         end if;
      end loop;
      return Result;
   end Hierarchy;

   package Positions is new Ada.Containers.Vectors (Positive, Natural);
   type Chapter_Menu is record
      Prefix, HTML : Unbounded_String;
      Offsets : Positions.Vector;
   end record;

   --  Retain just the last relative prefix to bound memory on deep books.
   procedure Prepare_Menu
     (Contents : Lists.Vector; Page, Prefix : String; Menu : in out Chapter_Menu;
      Root_Relative : Boolean := False)
   is
      Depth : Natural := 0;
      Started : Boolean := False;
      procedure Text (Value : String) is
      begin
         for C of Value loop
            Append (Menu.HTML, Markdown.Escape (C));
         end loop;
      end Text;
   begin
      Menu.Prefix := To_Unbounded_String (Prefix);
      Menu.HTML := Null_Unbounded_String;
      Menu.Offsets.Clear;
      for Node of Contents loop
         if Node.Depth > Depth then
            Append (Menu.HTML, "<ul>");
         elsif Started then
            Append (Menu.HTML, "</li>");
            for I in Node.Depth + 1 .. Depth loop
               Append (Menu.HTML, "</ul></li>");
            end loop;
         end if;
         Started := True;
         Depth := Node.Depth;
         Append (Menu.HTML, "<li>");
         case Node.Form is
            when Part =>
               Append (Menu.HTML, "<strong>");
               Text (To_String (Node.Label));
               Append (Menu.HTML, "</strong>");
            when Draft =>
               Append (Menu.HTML, "<span>");
               Text (To_String (Node.Label));
               Append (Menu.HTML, "</span>");
            when Chapter =>
               Append (Menu.HTML, "<a ");
               Menu.Offsets.Append (Length (Menu.HTML));
               Append (Menu.HTML, "href=""");
               Text ((if Root_Relative then "/" & To_String (Node.Page)
                      else Relative (Page, To_String (Node.Page))));
               Append (Menu.HTML, """>");
               Text (To_String (Node.Label));
               Append (Menu.HTML, "</a>");
         end case;
      end loop;
      for I in 0 .. Depth loop
         Append (Menu.HTML, "</li></ul>");
      end loop;
   end Prepare_Menu;

   procedure Render_Page
     (Config : Settings.Config; Contents : Lists.Vector; Current : Item;
      Position : Location; Menu : in out Chapter_Menu; Chapter_Number : Natural;
      Layout : Templates.Lists.Vector; Page : String; Document : Spans.Lists.Vector;
      Root_Relative : Boolean := False)
   is
      use Ada.Text_IO;
      Target : constant String := To_String (Config.Output) & "/" & Page;
      Output : File_Type;
      Prefix : constant String :=
        (if Root_Relative then "/_drama/" else Relative (Page, "_drama/"));

      function Link_To (Dest : String) return String is
        (if Root_Relative then "/" & Dest else Relative (Page, Dest));

      function Has (Name : String) return Boolean is
        (Config.Theme_Dir /= "" and then
         Ada.Directories.Exists (To_String (Config.Theme_Dir) & "/" & Name));

      procedure Text (Value : String) is
      begin
         for C of Value loop
            Put (Output, Markdown.Escape (C));
         end loop;
      end Text;

      procedure Navigation is

         procedure Link (Target, Label, Attributes : String) is
         begin
            Put (Output, "<a " & Attributes & "href=""");
            Text (Link_To (Target));
            Put (Output, """>");
            Text (Label);
            Put (Output, "</a>");
         end Link;
      begin
         Put_Line (Output, "<nav aria-label=""Chapters"" class=""chapters""><ul>");
         --  Only the active link differs between pages at the same depth.
         if Menu.Prefix /= Prefix then
            Prepare_Menu (Contents, Page, Prefix, Menu, Root_Relative);
         end if;
         declare
            procedure Write_Range (First, Last : Natural) is
               Start : Natural := First;
               Stop : Natural;
            begin
               while Start <= Last loop
                  Stop := Natural'Min (Start + 8191, Last);
                  Put (Output, Slice (Menu.HTML, Start, Stop));
                  Start := Stop + 1;
               end loop;
            end Write_Range;
         begin
            if Chapter_Number = 0 then
               Write_Range (1, Length (Menu.HTML));
            else
               declare
                  Split : constant Natural := Menu.Offsets (Chapter_Number);
               begin
                  Write_Range (1, Split);
                  Put (Output, "aria-current=""page"" ");
                  Write_Range (Split + 1, Length (Menu.HTML));
               end;
            end if;
         end;
         if Position.Previous /= "" then
            Link (To_String (Position.Previous), "Previous", "rel=""prev"" ");
         end if;
         if Position.Following /= "" then
            Link (To_String (Position.Following), "Next", "rel=""next"" ");
         end if;
         Put_Line (Output, "</nav>");
      end Navigation;

      procedure Reference (Node : Spans.Span) is
         use type Spans.Kind;
         use type Spans.URL_Kind;
         URL : constant String := To_String (Node.Value);
         Label : constant String := To_String (Node.Label);
         Kind : constant Spans.URL_Kind := Spans.Classify (URL);
         Hash : constant Natural := Ada.Strings.Fixed.Index (URL, "#");
         Dest : constant String :=
           (if Kind = Spans.Local then Spans.Destination (To_String (Current.Source), URL)
            else URL);
      begin
         if Kind = Spans.Unsafe or else Dest = "" then
            Text (Label);
            return;
         end if;
         Put (Output, (if Node.Form = Spans.Image then "<img src=""" else "<a href="""));
         if Kind = Spans.External or else Hash = 1 then
            Text (URL);
         else
            Text (Link_To (Dest));
            if Hash /= 0 then
               Text (URL (Hash .. URL'Last));
            end if;
         end if;
         if Node.Form = Spans.Image then
            Put (Output, """ alt=""");
            Text (Label);
            Put (Output, """>");
         else
            Put (Output, """>");
            Text (Label);
            Put (Output, "</a>");
         end if;
      end Reference;

      procedure Assets is
      begin
         Put_Line (Output, "<meta name=""drama-palette"" content="""
                   & To_String (Config.Palette) & """>");
         if Config.Can_Customize_Accent_Color then
            Put_Line (Output, "<meta name=""drama-accent-customizable"" content=""on"">");
         end if;
         if not Config.Allow_Palette then
            Put_Line (Output, "<meta name=""drama-allow-palette"" content=""off"">");
         end if;
         if not Config.Allow_Font_Size then
            Put_Line (Output, "<meta name=""drama-allow-size"" content=""off"">");
         end if;
         if not Config.Allow_Width then
            Put_Line (Output, "<meta name=""drama-allow-width"" content=""off"">");
         end if;
         Put_Line (Output, "<link rel=""stylesheet"" href=""" & Prefix & "reader.css"">");
         Put_Line (Output, "<script defer src=""" & Prefix & "index.js""></script>");
         if Has ("theme.css") then
            Put_Line (Output, "<link rel=""stylesheet"" href=""" & Prefix & "theme/theme.css"">");
         end if;
         if Has ("favicon.svg") then
            Put_Line (Output, "<link rel=""icon"" href=""" & Prefix & "theme/favicon.svg"">");
         end if;
         Put (Output, "<script defer src=""" & Prefix & "reader.js""></script>");
         if Has ("theme.js") then
            Put (Output, "<script defer src=""" & Prefix & "theme/theme.js""></script>");
         end if;
      end Assets;

      procedure Appearance is
      begin
         Put (Output, "<details id=""appearance"" hidden><summary>Appearance</summary></details>");
      end Appearance;

      procedure Header is
      begin
         Put_Line (Output, "<a class=""skip"" href=""#drama-main"">Skip to content</a>");
         Put (Output, "<header><a class=""home"" href=""" & Link_To ("index.html") & """>");
         if Has ("logo.svg") then
            Put (Output, "<img alt="""" src=""" & Prefix & "theme/logo.svg"">");
         end if;
         Text (To_String (Config.Title));
         Put_Line (Output, "</a><div id=""search"" role=""search"" hidden>"
                   & "<input type=""search"" aria-label=""Search chapters"" placeholder=""Search chapters  /"""
                   & (if Config.Fuzzy then "" else " data-fuzzy=""false""")
                   & (if Config.Suggestions then "" else " data-suggestions=""false""")
                   & " data-max-results=""" & Ada.Strings.Fixed.Trim
                     (Config.Max_Results'Image, Ada.Strings.Both) & """>"
                   & "<div id=""results""></div></div>");
         if Config.Header_URL /= "" then
            Put (Output, "<a class=""header-link"" href=""");
            Text (To_String (Config.Header_URL));
            Put (Output, """>");
            Text (To_String (Config.Header_Label));
            Put (Output, "</a>");
         end if;
         if Config.Layout = "book" and then not Has ("page.html") then
            Appearance;
         end if;
         Put_Line (Output, "</header>");
      end Header;

      Headings : constant Heading_Lists.Vector := Hierarchy (Document);

      procedure Section_Number (Index : Positive) is
      begin
         if Config.Section_Numbering then
            Put (Output, "<span class=""section-number"">"
                 & To_String (Headings (Index).Number) & "</span> ");
         end if;
      end Section_Number;

      Page_Meta : constant Includes.Metadata :=
        (if Current.Source /= "" then
            Includes.Read_Metadata (To_String (Config.Source), To_String (Current.Source))
         else (others => Null_Unbounded_String));

      procedure Article_Status is
         S : constant String := To_String (Page_Meta.Status);
      begin
         if S = "" then
            return;
         end if;
         Put (Output, "<aside class=""article-status"" data-status=""" & S & """ role=""note"">");
         if S = "stub" then
            Put (Output, "<strong>Stub article</strong> This article is a stub and still being written.");
         elsif S = "draft" then
            Put (Output, "<strong>Draft</strong> This article is a draft and may change significantly.");
         elsif S = "incomplete" then
            Put (Output, "<strong>Incomplete</strong> This article is incomplete and needs additional detail.");
         elsif S = "deprecated" then
            Put (Output, "<strong>Deprecated</strong> This article describes deprecated behavior.");
         end if;
         Put_Line (Output, "</aside>");
      end Article_Status;

      procedure Article is
         Index : Natural := 0;
      begin
         Put_Line (Output, "<main id=""drama-main"" tabindex=""-1"">");
         Article_Status;
         for Node of Document loop
            declare
               S : constant String := To_String (Node.Value);
            begin
               case Node.Form is
                  when Spans.Markup => Put (Output, S);
                  when Spans.Literal => Text (S);
                  when Spans.Link | Spans.Image => Reference (Node);
                  when Spans.Anchor =>
                     Put (Output, "<" & To_String (Node.Label) & " id=""");
                     Text (S);
                     Put (Output, """>");
                     if Spans.Is_Heading (Node) then
                        Index := Index + 1;
                        Section_Number (Index);
                     end if;
               end case;
            end;
         end loop;
         Put (Output, "</main>");
      end Article;

      Branch : constant String := Web_Links.Encode (To_String (Config.Branch));
      Revision : constant String := To_String (Config.Revision);
      Source : constant String := "/" & Web_Links.Encode
        ((if Config.Prefix = "" then "" else To_String (Config.Prefix) & "/")
         & To_String (Config.Source & "/" & Current.Source));
      function Pinned_Path return String is ("blob/" & Revision & Source);

      procedure Source_Info is
         Date : constant String :=
           To_String (if Page_Meta.Updated /= "" then Page_Meta.Updated else Config.Updated);
      begin
         if Date = "" and Revision = "" then
            return;
         end if;
         Put (Output, "<p class=""source-metadata"">");
         if Date /= "" then
            Put (Output, "Edition <time datetime=""" & Date & """>" & Date & "</time>");
         end if;
         if Revision /= "" then
            if Date /= "" then
               Put (Output, " &middot; ");
            end if;
            Put (Output, "Revision <a href=""");
            Text (To_String (Config.Repository) & "/" & Pinned_Path);
            Put (Output, """ title=""" & Revision & """>" & Revision (1 .. 12) & "</a>");
         end if;
         Put (Output, "</p>");
      end Source_Info;

      procedure Tools is
         procedure Action (Label, Path : String) is
         begin
            Put (Output, "<li><a href=""");
            Text (To_String (Config.Repository) & "/" & Path);
            Put (Output, """>" & Label & "</a></li>");
         end Action;
      begin
         if Config.Repository = "" then
            return;
         end if;
         Put (Output, "<nav aria-label=""Page tools"" class=""tools""><ul>");
         if Revision /= "" or Branch /= "" then
            Action ("View source", "blob/" & (if Revision /= "" then Revision else Branch) & Source);
         end if;
         if Branch /= "" then
            Action ("Edit page", "edit/" & Branch & Source);
            Action ("View history", "commits/" & Branch & Source);
         end if;
         if Revision /= "" then
            Action ("Permanent source link", Pinned_Path);
         end if;
         Action ("Report issue", "issues/new");
         Put (Output, "</ul></nav>");
      end Tools;

      procedure Breadcrumbs is
         procedure Parent (Label, Destination : String) is
         begin
            Put (Output, "<li><a href=""");
            Text (Link_To (Destination));
            Put (Output, """>");
            Text (Label);
            Put (Output, "</a></li>");
         end Parent;
      begin
         if Position.Trail.Is_Empty then
            return;
         end if;
         Put (Output, "<nav aria-label=""Breadcrumbs"" class=""breadcrumbs""><ol>");
         if Chapter_Number > 1 then
            Parent (To_String (Config.Title), "index.html");
         end if;
         for Node of Position.Trail loop
            if Node = Current then
               Put (Output, "<li aria-current=""page"">");
               Text (To_String (Node.Label));
               Put (Output, "</li>");
            elsif Node.Page /= "" then
               Parent (To_String (Node.Label), To_String (Node.Page));
            else
               Put (Output, "<li>");
               Text (To_String (Node.Label));
               Put (Output, "</li>");
            end if;
         end loop;
         Put (Output, "</ol></nav>");
      end Breadcrumbs;

      procedure Outline is
         use type Spans.Kind;
         Closing : Unbounded_String;
         Index, Depth : Natural := 0;

         procedure Start_Heading (Next : Positive) is
         begin
            if Depth = 0 then
               Put (Output, "<nav aria-label=""On this page"" class=""outline""><ul>");
            elsif Next > Depth then
               Put (Output, "<ul>");
            else
               Put (Output, "</li>");
               for I in Next + 1 .. Depth loop
                  Put (Output, "</ul></li>");
               end loop;
            end if;
            Depth := Next;
         end Start_Heading;
      begin

         for Node of Document loop
            if Spans.Is_Heading (Node) then
               Index := Index + 1;
               Start_Heading (Headings (Index).Depth);
               Closing := "</" & Node.Label & ">" & LF;
               Put (Output, "<li><a href=""#");
               Text (To_String (Node.Value));
               Put (Output, """>");
               Section_Number (Index);
            elsif Closing /= "" then
               case Node.Form is
                  when Spans.Literal => Text (To_String (Node.Value));
                  when Spans.Link | Spans.Image => Text (To_String (Node.Label));
                  when others =>
                     if Node.Value = Closing then
                        Put (Output, "</a>");
                        Closing := Null_Unbounded_String;
                     end if;
               end case;
            end if;
         end loop;
         if Depth > 0 then
            for I in 1 .. Depth loop
               Put (Output, "</li></ul>");
            end loop;
            Put (Output, "</nav>");
         end if;
      end Outline;
   begin
      Settings.Validate (Target);
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Target));
      Create (Output, Out_File, Target);
      for Part of Layout loop
         case Part.Kind is
            when Templates.Literal => Put (Output, To_String (Part.Text));
            when Templates.Language =>
               if Config.Head (Settings.Language) /= "" then
                  Put (Output, " lang=""" & To_String (Config.Head (Settings.Language)) & """");
               end if;
            when Templates.Head_Metadata =>
               Metadata.Write (Output, Config, Current, Page_Meta, Chapter_Number, Document,
                               Position, (for some F of Layout => F.Kind = Templates.Breadcrumbs));
            when Templates.Title =>
               if Config.Head (Settings.Title_Template) /= "" then
                  Text (Metadata.Title (Config, To_String (Current.Label)));
               elsif Root_Relative then
                  Put (Output, "404 &mdash; ");
               elsif Config.Layout = "wiki" and then Current.Label /= Config.Title then
                  Text (To_String (Current.Label));
                  Put (Output, " &mdash; ");
               end if;
               if Config.Head (Settings.Title_Template) = "" then
                  Text (To_String (Config.Title));
               end if;
            when Templates.Assets => Assets;
            when Templates.Header => Header;
            when Templates.Navigation => Navigation;
            when Templates.Article => Article;
            when Templates.Breadcrumbs => Breadcrumbs;
            when Templates.Outline => Outline;
            when Templates.Appearance => Appearance;
            when Templates.Metadata => Source_Info;
            when Templates.Tools => Tools;
            when Templates.Footer =>
               Put (Output, "<footer>");
               Text (To_String (if Config.Footer = "" then Config.Title else Config.Footer));
               Put (Output, "</footer>");
         end case;
      end loop;
      Close (Output);
   end Render_Page;

   function Layout_For (Config : Settings.Config) return Templates.Lists.Vector is
   begin
      Publication.Theme_Files (To_String (Config.Theme_Dir), To_String (Config.Source));
      declare
         Layout : constant Templates.Lists.Vector :=
           Templates.Load (To_String (Config.Theme_Dir), Config.Layout = "wiki",
                           Config.Footer /= "", Config.Source_Metadata);
         Sample : constant String := Metadata.Title (Config, "Example");
      begin
         if (for some V of Config.Head => V /= "") and then
           (for all F of Layout => F.Kind /= Templates.Head_Metadata)
         then
            raise Ada.Text_IO.Data_Error with "add {{head-metadata}} to the theme head";
         end if;
         return Layout;
      end;
   end Layout_For;

   procedure Build (Output_Override : String := "") is
      Config : constant Settings.Config := Settings.Load (Output_Override);
      Layout : constant Templates.Lists.Vector := Layout_For (Config);
      Contents : constant Lists.Vector := Read (To_String (Config.Source));
      Book : constant Documents.Pages.Map := Documents.Load (To_String (Config.Source), Contents);
      Menu : Chapter_Menu;
      Position : Location;
      Chapter_Number : Natural := 0;
      Index : Natural := 0;
      Root : constant String := To_String (Config.Output);
      Staging : constant String := Root & ".drama-tmp";
      Temporary : Settings.Config := Config;
   begin
      Metadata.Check_Assets (Config, Contents);
      Settings.Validate (Staging);
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Root));
      Ada.Directories.Create_Directory (Staging);
      Temporary.Output := To_Unbounded_String (Staging);
      begin
         Reader.Write (Staging, Contents, Book);
         for Current of Contents loop
            Index := Index + 1;
            Advance (Contents, Index, Position);
            if Current.Form = Chapter then
               declare
                  Doc : Spans.Lists.Vector renames Book (To_String (Current.Page));
               begin
                  Chapter_Number := Chapter_Number + 1;
                  if Chapter_Number = 1 and Current.Page /= "index.html" then
                     Render_Page (Temporary, Contents, Current, Position, Menu, Chapter_Number,
                               Layout, "index.html", Doc);
                  end if;
                  Render_Page (Temporary, Contents, Current, Position, Menu, Chapter_Number,
                               Layout, To_String (Current.Page), Doc);
               end;
            end if;
         end loop;
         if Config.Not_Found /= "" then
            declare
               NF_Path : constant String := To_String (Config.Not_Found);
               NF_Doc : constant Spans.Lists.Vector :=
                 Spans.Parse (Blocks.Read (To_String (Config.Source), NF_Path));
               NF_Item : constant Item :=
                 (Chapter, 0, 1, To_Unbounded_String ("Not Found"),
                  Config.Not_Found, To_Unbounded_String ("404.html"));
               Empty_Pos : Location;
            begin
               if Book.Contains ("404.html") then
                  raise Ada.Text_IO.Data_Error with "404.html conflicts with an existing chapter";
               end if;
               Render_Page (Temporary, Contents, NF_Item, Empty_Pos, Menu, 0,
                            Layout, "404.html", NF_Doc, Root_Relative => True);
            end;
         end if;
         Discovery.Write (Temporary, Contents);
         Publication.Theme_Files (To_String (Config.Theme_Dir), To_String (Config.Source), Staging);
         Publication.Publish (To_String (Config.Source), Staging, Root);
      exception
         when others =>
            Ada.Directories.Delete_Tree (Staging);
            raise;
      end;
   end Build;

   procedure Check is
      Config : constant Settings.Config := Settings.Load;
      Layout : constant Templates.Lists.Vector := Layout_For (Config);
   begin
      Documents.Check (To_String (Config.Source), To_String (Config.Not_Found));
      Metadata.Check_Assets (Config, Read (To_String (Config.Source)));
   end Check;

   procedure Clean is
      Config : constant Settings.Config := Settings.Load;
   begin
      Publication.Clean (To_String (Config.Output));
   end Clean;
end Books;
