with Includes;
with Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;
with Markdown;
with Scanner; use Scanner;
with Settings;

package body Blocks is
   function Read
     (Root, Chapter : String;
      On_Test : access procedure (Name : String; Line : Positive; Script : String) := null)
      return Tokens.Vector is
      Path : constant String := Root & "/" & Chapter;
      Result : Tokens.Vector;
      Number, Quotes, Depth, Fence : Natural := 0;
      Test_Line : Natural := 0;
      Script : Unbounded_String;
      Marker : Character := ' ';
      Hard_Break : Boolean := False;
      Paragraph, In_Table : Boolean := False;
      type List_Level is record
         Indent : Natural;
         Tag : String (1 .. 2);
      end record;
      Stack : array (1 .. 64) of List_Level;

      procedure Emit (S : String; Form : Kind := Markup) is
      begin
         Result.Append (Token'(Form, Number, To_Unbounded_String (S)));
      end Emit;

      procedure Finish is
      begin
         if Paragraph then
            Emit ("</p>" & ASCII.LF);
            Paragraph := False;
         end if;
      end Finish;

      procedure Pop is
      begin
         Emit ("</li></" & Stack (Depth).Tag & ">" & ASCII.LF);
         Depth := Depth - 1;
      end Pop;

      procedure Set_Quotes (Count : Natural) is
      begin
         if Count /= Quotes then
            Finish;
            while Depth > 0 loop
               Pop;
            end loop;
            for I in Count + 1 .. Quotes loop
               Emit ("</blockquote>");
            end loop;
            for I in Quotes + 1 .. Count loop
               Emit ("<blockquote>");
            end loop;
            Quotes := Count;
         end if;
      end Set_Quotes;

      procedure Row (S, Tag : String) is
         First : Positive := S'First;
         procedure Cell (Last : Natural) is
         begin
            Emit ("<" & Tag & ">");
            Emit (Settings.Trim (S (First .. Last)), Prose);
            Emit ("</" & Tag & ">");
         end Cell;
      begin
         Emit ("<tr>");
         for I in S'Range loop
            if S (I) = '|' then
               if I /= S'First then
                  Cell (I - 1);
               end if;
               First := I + 1;
            end if;
         end loop;
         if First <= S'Last then
            Cell (S'Last);
         end if;
         Emit ("</tr>" & ASCII.LF);
      end Row;

      procedure End_Table is
      begin
         if In_Table then
            Emit ("</tbody></table>" & ASCII.LF);
            In_Table := False;
         end if;
      end End_Table;

      procedure Parse (Raw : String; Line : Positive) is
         Offset, Count : Natural := 0;
      begin
         Number := Line;
         if Fence > 0 then
            declare
               S : constant String := Settings.Trim (Raw);
               N : constant Natural := Run (S, 0, Marker);
            begin
               if N >= Fence and N = S'Length then
                  Emit ("</code></pre>" & ASCII.LF);
                  if Test_Line > 0 then
                     On_Test (Chapter, Test_Line, To_String (Script));
                     Script := Null_Unbounded_String;
                     Test_Line := 0;
                  end if;
                  Fence := 0;
               else
                  if Test_Line > 0 then
                     Append (Script, Raw & ASCII.LF);
                  end if;
                  Emit (Raw & ASCII.LF, Literal);
               end if;
            end;
            return;
         end if;

         while Offset < Raw'Length and then Raw (Raw'First + Offset) = '>' loop
            Count := Count + 1;
            if Count > Stack'Length then
               raise Data_Error with Path & Number'Image & ": quote nesting exceeds 64";
            end if;
            Offset := Offset + 1;
            if Offset < Raw'Length and then Raw (Raw'First + Offset) = ' ' then
               Offset := Offset + 1;
            end if;
         end loop;
         if Count /= Quotes then
            End_Table;
         end if;
         Set_Quotes (Count);
         declare
            Start : constant Natural := Run (Raw, Offset, ' ');
            Indent : constant Natural := Start - Offset;
            S : constant String := Settings.Trim (Raw (Raw'First + Start .. Raw'Last));
            Level : constant Natural := Markdown.Heading_Level (S);
            Prefix : Natural := 0;
            Tag : String (1 .. 2) := "ul";
         begin
            if In_Table and then Ada.Strings.Fixed.Index (S, "|") /= 0 then
               Row (S, "td");
               return;
            end if;
            End_Table;
            if Paragraph and then Ada.Strings.Fixed.Index (S, "|") /= 0
              and then Ada.Strings.Fixed.Index (S, "-") /= 0
              and then (for all C of S => C in '-' | '|' | ':' | ' ')
              and then Result (Result.Last_Index - 1).Value = "<p>"
              and then Index (Result.Last_Element.Value, "|") /= 0
            then
               declare
                  Header : constant String := To_String (Result.Last_Element.Value);
               begin
                  Result.Delete_Last (2);
                  Paragraph := False;
                  Number := Number - 1;
                  Emit ("<table><thead>");
                  Row (Header, "th");
                  Number := Number + 1;
                  Emit ("</thead><tbody>");
                  In_Table := True;
                  return;
               end;
            end if;
            if S'Length >= 2 and then S (1) in '-' | '*' | '+' and then S (2) = ' ' then
               Prefix := 2;
            else
               for I in S'Range loop
                  exit when S (I) not in '0' .. '9';
                  if I + 2 <= S'Last and then S (I + 1 .. I + 2) = ". " then
                     Tag := "ol";
                     Prefix := I + 2;
                     exit;
                  end if;
               end loop;
            end if;
            if Prefix > 0 then
               Finish;
               while Depth > 0 and then Stack (Depth).Indent > Indent loop
                  Pop;
               end loop;
               if Depth > 0 and then Stack (Depth).Indent = Indent
                 and then Stack (Depth).Tag /= Tag
               then
                  Pop;
               end if;
               if Depth = 0 or else Stack (Depth).Indent < Indent then
                  if Depth = Stack'Last then
                     raise Data_Error with Path & Number'Image & ": list nesting exceeds 64";
                  end if;
                  Depth := Depth + 1;
                  Stack (Depth) := (Indent, Tag);
                  Emit ("<" & Tag & ">");
               else
                  Emit ("</li>");
               end if;
               Emit ("<li>");
               Emit (S (Prefix + 1 .. S'Last), Prose);
               return;
            end if;
            while Depth > 0 loop
               Pop;
            end loop;
            if S = "" then
               Finish;
            elsif S (1) in '~' | '`' and then Run (S, 0, S (1)) >= 3 then
               Finish;
               Marker := S (1);
               Fence := Run (S, 0, Marker);
               if On_Test /= null and then Settings.Trim (S (Fence + 1 .. S'Last)) = "sh,test" then
                  Test_Line := Number;
               end if;
               Emit ("<pre><code>");
            elsif Level > 0 then
               Finish;
               Emit (S, Heading);
            else
               if Paragraph then
                  Emit ((if Hard_Break then "<br>" else " "));
               else
                  Emit ("<p>");
                  Paragraph := True;
               end if;
               declare
                  Slash : Natural := 0;
               begin
                  for I in reverse S'Range loop
                     exit when S (I) /= '\';
                     Slash := Slash + 1;
                  end loop;
                  Hard_Break := Slash mod 2 = 1 or else
                    (Raw'Length >= 2 and then Raw (Raw'Last - 1 .. Raw'Last) = "  ");
                  Emit (S (1 .. S'Last - Slash mod 2), Prose);
               end;
            end if;
         end;
      end Parse;
   begin
      Includes.Read (Root, Chapter, Parse'Access);
      if Test_Line > 0 then
         raise Data_Error with Path & ":" & Settings.Trim (Test_Line'Image) & ": unclosed sh,test";
      end if;
      if Fence > 0 then
         Emit ("</code></pre>" & ASCII.LF);
      end if;
      End_Table;
      Finish;
      Set_Quotes (0);
      while Depth > 0 loop
         Pop;
      end loop;
      return Result;
   end Read;
end Blocks;
