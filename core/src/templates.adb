with Source_Line;
with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;

package body Templates is
   LF : constant Character := ASCII.LF;
   Head : constant String :=
     "<!doctype html>" & LF & "<html{{language}}><head><meta charset=""utf-8"">" & LF
     & "<meta name=""viewport"" content=""width=device-width, initial-scale=1"">" & LF
     & "<title>{{title}}</title>" & LF & "{{head-metadata}}{{assets}}</head>";

   function Load (Directory : String; Wiki, Show_Footer, Show_Metadata : Boolean) return Lists.Vector is
      Book_Body : constant String :=
        "<body>{{header}}<div class=""layout"">{{navigation}}"
        & (if Show_Metadata then "<div class=""reading"">{{article}}{{metadata}}</div>"
           else "{{article}}") & "</div>";

      Wiki_Body : constant String :=
        "<body class=""wiki"">{{header}}<div class=""wiki-layout"">"
        & "<details open class=""chapters-rail""><summary>Chapters</summary>{{navigation}}</details>"
        & "<div class=""reading"">{{breadcrumbs}}{{article}}"
        & (if Show_Metadata then "{{metadata}}" else "") & "</div>"
        & "<details open class=""page-rail""><summary>On this page</summary>{{outline}}{{tools}}{{appearance}}</details>"
        & "</div>";

      Path : constant String := Directory & "/page.html";
      Result : Lists.Vector;
      Seen : array (Slot) of Boolean := (others => False);
      File : File_Type;

      function Name (Key : Slot) return String is
        (if Key = Head_Metadata then "head-metadata" else Ada.Characters.Handling.To_Lower (Key'Image));

      procedure Fail (Reason : String) with No_Return is
      begin
         raise Data_Error with Path & ": " & Reason;
      end Fail;

      procedure Parse (Line : String) is
         use Ada.Strings.Fixed;
         Pos : Positive := Line'First;
         First, Last : Natural;
         Key : Slot;
      begin
         while Pos <= Line'Last loop
            First := Index (Line, "{{", From => Pos);
            if First = 0 then
               First := Line'Last + 1;
            end if;
            if First > Pos then
               Result.Append (Fragment'(Literal, To_Unbounded_String (Line (Pos .. First - 1))));
            end if;
            exit when First > Line'Last;
            Last := Index (Line (First + 2 .. Line'Last), "}}");
            if Last = 0 then
               Fail ("unterminated slot");
            end if;
            Key := Literal;
            for Candidate in Title .. Footer loop
               if Name (Candidate) = Line (First + 2 .. Last - 1) then
                  Key := Candidate;
               end if;
            end loop;
            if Key = Literal then
               Fail ("unknown slot " & Line (First .. Last + 1));
            elsif Seen (Key) then
               Fail ("duplicate slot " & Name (Key));
            end if;
            Seen (Key) := True;
            Result.Append (Fragment'(Key, Null_Unbounded_String));
            Pos := Last + 2;
         end loop;
      end Parse;
   begin
      if Directory = "" or else not Ada.Directories.Exists (Path) then
         Parse (Head & (if Wiki then Wiki_Body else Book_Body)
                & (if Show_Footer then "{{footer}}" else "") & LF & "</body></html>" & LF);
      else
         Open (File, In_File, Path);
         while not End_Of_File (File) loop
            Parse (Source_Line (File) & LF);
         end loop;
         Close (File);
      end if;
      for Key in Title .. Article loop
         if not Seen (Key) then
            Fail ("missing slot " & Name (Key));
         end if;
      end loop;
      return Result;
   end Load;
end Templates;
