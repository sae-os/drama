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
     (Config : Settings.Config; Contents : Lists.Vector; Current : Item; Page : String)
   is
      use Ada.Text_IO;
      Source : constant String := To_String (Config.Source & "/" & Current.Source);
      Target : constant String := To_String (Config.Output) & "/" & Page;
      Input, Output : File_Type;
      In_Paragraph : Boolean := False;

      procedure Finish_Paragraph is
      begin
         if In_Paragraph then
            Put_Line (Output, "</p>");
            In_Paragraph := False;
         end if;
      end Finish_Paragraph;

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

      procedure Inline_Text (Line : String) is
         use Ada.Strings.Fixed;
         Start : Positive := Line'First;
         Left, Mid, Last : Natural;
      begin
         while Start <= Line'Last loop
            Left := Index (Line (Start .. Line'Last), "[");
            exit when Left = 0;
            Mid := Index (Line (Left .. Line'Last), "](");
            exit when Mid = 0;
            Last := Index (Line (Mid .. Line'Last), ")");
            exit when Last = 0;
            Text (Line (Start .. Left - 1));
            declare
               Link : constant String := Line (Mid + 2 .. Last - 1);
               Hash : constant Natural := Index (Link, "#");
               Stop : constant Natural := (if Hash = 0 then Link'Last else Hash - 1);
               Path : constant String := Link (Link'First .. Stop);
               Found : Boolean := False;
            begin
               if Path'Length > 3 and then Path (Stop - 2 .. Stop) = ".md"
                 and then Index (Path, ":") = 0
               then
                  declare
                     Dest : constant String := Resolve (To_String (Current.Source), Path);
                  begin
                     for Other of Contents loop
                        if Other.Source = Dest and Other.Form = Chapter then
                           Put (Output, "<a href=""");
                           Text (Relative (Page, To_String (Other.Page)) & Link (Stop + 1 .. Link'Last));
                           Put (Output, """>");
                           Text (Line (Left + 1 .. Mid - 1));
                           Put (Output, "</a>");
                           Found := True;
                           exit;
                        end if;
                     end loop;
                  end;
               end if;
               if not Found then
                  Text (Line (Left .. Last));
               end if;
            end;
            Start := Last + 1;
         end loop;
         Text (Line (Start .. Line'Last));
      end Inline_Text;

      procedure Render (Line : String) is
         Level : constant Natural := Markdown.Heading_Level (Line);
      begin
         if (for all C of Line => C in ' ' | ASCII.HT | ASCII.CR) then
            Finish_Paragraph;
         elsif Level > 0 then
            declare
               Tag : constant String := "h" & Ada.Strings.Fixed.Trim
                 (Level'Image, Ada.Strings.Both);
            begin
               Finish_Paragraph;
               Put (Output, "<" & Tag & ">");
               if Line'Length > Level + 1 then
                  Text (Line (Line'First + Level + 1 .. Line'Last));
               end if;
               Put_Line (Output, "</" & Tag & ">");
            end;
         else
            if In_Paragraph then
               Put (Output, ' ');
            else
               Put (Output, "<p>");
               In_Paragraph := True;
            end if;
            Inline_Text (Line);
         end if;
      end Render;
   begin
      Settings.Validate (Source);
      Settings.Validate (Target);
      Open (Input, In_File, Source);
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Target));
      Create (Output, Out_File, Target);
      Put_Line (Output, "<!doctype html>");
      Put (Output, "<html><head><meta charset=""utf-8"">"
                & "<title>");
      Text (To_String (Config.Title));
      Put_Line (Output, "</title></head><body>");
      Navigation;
      while not End_Of_File (Input) loop
         Render (Get_Line (Input));
      end loop;
      Finish_Paragraph;
      Put_Line (Output, "</body></html>");
      Close (Input);
      Close (Output);
   end Render_Page;

   procedure Build is
      Config : constant Settings.Config := Settings.Load;
      Contents : constant Lists.Vector := Read (To_String (Config.Source));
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
               if First and Current.Page /= "index.html" then
                  Render_Page (Temporary, Contents, Current, "index.html");
               end if;
               First := False;
               Render_Page (Temporary, Contents, Current, To_String (Current.Page));
            end if;
         end loop;
         Publication.Publish (To_String (Config.Source), Staging, Root);
      exception
         when others =>
            Ada.Directories.Delete_Tree (Staging);
            raise;
      end;
   end Build;

   procedure Clean is
      Config : constant Settings.Config := Settings.Load;
   begin
      Publication.Clean (To_String (Config.Output));
   end Clean;
end Books;
