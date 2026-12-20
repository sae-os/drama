with Reader;
with Spans;
with Documents;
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

   procedure Render_Page
     (Config : Settings.Config; Contents : Lists.Vector; Current : Item;
      Page : String; Document : Spans.Lists.Vector)
   is
      use Ada.Text_IO;
      Target : constant String := To_String (Config.Output) & "/" & Page;
      Output : File_Type;
      Prefix : constant String := Relative (Page, "_drama/");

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
         Depth : Natural := 0;
         Previous, Following : Unbounded_String;
         Seen, Started : Boolean := False;

         procedure Link (Target, Label, Attributes : String) is
         begin
            Put (Output, "<a " & Attributes & "href=""");
            Text (Relative (Page, Target));
            Put (Output, """>");
            Text (Label);
            Put (Output, "</a>");
         end Link;
      begin
         Put_Line (Output, "<nav aria-label=""Chapters""><ul>");
         for Node of Contents loop
            if Node.Depth > Depth then
               Put (Output, "<ul>");
            elsif Started then
               Put (Output, "</li>");
               for I in Node.Depth + 1 .. Depth loop
                  Put (Output, "</ul></li>");
               end loop;
            end if;
            Started := True;
            Depth := Node.Depth;
            Put (Output, "<li>");
            case Node.Form is
               when Part =>
                  Put (Output, "<strong>");
                  Text (To_String (Node.Label));
                  Put (Output, "</strong>");
               when Draft =>
                  Put (Output, "<span>");
                  Text (To_String (Node.Label));
                  Put (Output, "</span>");
               when Chapter =>
                  Link (To_String (Node.Page), To_String (Node.Label),
                        (if Node = Current then "aria-current=""page"" " else ""));
                  if Node = Current then
                     Seen := True;
                  elsif not Seen then
                     Previous := Node.Page;
                  elsif Following = "" then
                     Following := Node.Page;
                  end if;
            end case;
         end loop;
         for I in 0 .. Depth loop
            Put (Output, "</li></ul>");
         end loop;
         if Previous /= "" then
            Link (To_String (Previous), "Previous", "rel=""prev"" ");
         end if;
         if Following /= "" then
            Link (To_String (Following), "Next", "rel=""next"" ");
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
            Text (Relative (Page, Dest));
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
   begin
      Settings.Validate (Target);
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Target));
      Create (Output, Out_File, Target);
      Put_Line (Output, "<!doctype html>");
      Put_Line (Output, "<html><head><meta charset=""utf-8"">");
      Put_Line (Output, "<meta name=""viewport"" content=""width=device-width, initial-scale=1"">");
      Put (Output, "<link rel=""stylesheet"" href=""" & Prefix & "reader.css"">"
                & "<title>");
      Text (To_String (Config.Title));
      Put_Line (Output, "</title>");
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
      Put_Line (Output, "</head><body>");
      Put_Line (Output, "<a class=""skip"" href=""#drama-main"">Skip to content</a>");
      Put (Output, "<header><a href=""" & Relative (Page, "index.html") & """>");
      if Has ("logo.svg") then
         Put (Output, "<img alt="""" src=""" & Prefix & "theme/logo.svg"">");
      end if;
      Text (To_String (Config.Title));
      Put_Line (Output, "</a><div id=""search"" role=""search"" hidden>"
                & "<input type=""search"" aria-label=""Search chapters"" placeholder=""Search chapters  /"">"
                & "<div id=""results"" aria-live=""polite""></div></div></header>");
      Put_Line (Output, "<div class=""layout"">");
      Navigation;
      Put_Line (Output, "<main id=""drama-main"" tabindex=""-1"">");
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
            end case;
         end;
      end loop;
      Put_Line (Output, "</main></div>");
      Put_Line (Output, "</body></html>");
      Close (Output);
   end Render_Page;

   procedure Build is
      Config : constant Settings.Config := Settings.Load;
      Contents : constant Lists.Vector := Read (To_String (Config.Source));
      Book : constant Documents.Pages.Map := Documents.Load (To_String (Config.Source), Contents);
      First : Boolean := True;
      Root : constant String := To_String (Config.Output);
      Staging : constant String := Root & ".drama-tmp";
      Temporary : Settings.Config := Config;
   begin
      Settings.Validate (Staging);
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Root));
      Ada.Directories.Create_Directory (Staging);
      Temporary.Output := To_Unbounded_String (Staging);
      begin
         for Current of Contents loop
            if Current.Form = Chapter then
               declare
                  Doc : Spans.Lists.Vector renames Book (To_String (Current.Page));
               begin
                  if First and Current.Page /= "index.html" then
                     Render_Page (Temporary, Contents, Current, "index.html", Doc);
                  end if;
                  First := False;
                  Render_Page (Temporary, Contents, Current, To_String (Current.Page), Doc);
               end;
            end if;
         end loop;
         Reader.Write (Staging, Contents, Book);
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
   begin
      Publication.Theme_Files (To_String (Config.Theme_Dir), To_String (Config.Source));
      Documents.Check (To_String (Config.Source));
   end Check;

   procedure Clean is
      Config : constant Settings.Config := Settings.Load;
   begin
      Publication.Clean (To_String (Config.Output));
   end Clean;
end Books;
