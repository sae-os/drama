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

   procedure Build is
      use Ada.Text_IO;
      Config : constant Settings.Config := Settings.Load;
      Root : constant String := To_String (Config.Output);
      Source : constant String := To_String (Config.Source) & "/introduction.md";
      Target : constant String := Root & "/index.html";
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
            Text (Line);
         end if;
      end Render;
   begin
      Settings.Validate (Source);
      Settings.Validate (Target);
      Open (Input, In_File, Source);
      Ada.Directories.Create_Path (Root);
      Create (Output, Out_File, Target);
      Put_Line (Output, "<!doctype html>");
      Put (Output, "<html><head><meta charset=""utf-8"">"
                & "<title>");
      Text (To_String (Config.Title));
      Put_Line (Output, "</title></head><body>");
      while not End_Of_File (Input) loop
         Render (Get_Line (Input));
      end loop;
      Finish_Paragraph;
      Put_Line (Output, "</body></html>");
      Close (Input);
      Close (Output);
   end Build;
end Books;
