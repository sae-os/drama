with Ada.Characters.Handling;
with Includes;
with Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;
with Markdown;
with Scanner; use Scanner;
with Settings;

package body Blocks is
   function Language_Name (Token : String) return String is
      Name : constant String := Ada.Characters.Handling.To_Lower (Token);
   begin
      if Name in "sh" | "shell" then return "Shell";
      elsif Name = "bash" then return "Bash";
      elsif Name = "ada" then return "Ada";
      elsif Name = "rust" then return "Rust";
      elsif Name = "haskell" then return "Haskell";
      elsif Name in "py" | "python" then return "Python";
      elsif Name in "js" | "javascript" then return "JavaScript";
      elsif Name in "md" | "markdown" then return "Markdown";
      elsif Name = "scheme" then return "Scheme";
      elsif Name = "nix" then return "Nix";
      elsif Name = "gleam" then return "Gleam";
      elsif Name in "toml" | "json" | "yaml" | "html" | "css" | "c" | "c++" then
         return Ada.Characters.Handling.To_Upper (Token);
      else
         return Token;
      end if;
   end Language_Name;

   function Read
     (Root, Chapter : String;
      On_Test : access procedure (Name : String; Line : Positive; Script : String) := null)
      return Tokens.Vector is
      Path : constant String := Root & "/" & Chapter;
      Result : Tokens.Vector;
      Number, Quotes, Depth, Fence : Natural := 0;
      Test_Line : Natural := 0;
      Script : Unbounded_String;
      In_Figure : Boolean := False;
      Fence_Indent : Natural := 0;
      Marker : Character := ' ';
      In_Math, Indented : Boolean := False;
      Blank_Lines : Natural := 0;
      Details : Natural := 0;
      In_Note, In_Definitions : Boolean := False;
      Hard_Break : Boolean := False;
      Paragraph, In_Table : Boolean := False;
      type List_Level is record
         Indent : Natural;
         Tag : String (1 .. 2);
         Bullet : Character;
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

      package Cells is new Ada.Containers.Vectors (Positive, Unbounded_String);
      Alignment : Cells.Vector;

      function Split (S : String) return Cells.Vector is
         Parts : Cells.Vector;
         Current : Unbounded_String;
         I : Positive := S'First;
         procedure Push is
         begin
            Parts.Append (To_Unbounded_String (Settings.Trim (To_String (Current))));
            Current := Null_Unbounded_String;
         end Push;
      begin
         while I <= S'Last loop
            if S (I) = '\' and then I < S'Last and then S (I + 1) = '|' then
               Append (Current, '|');
               I := I + 1;
            elsif S (I) = '|' then
               if I /= S'First then
                  Push;
               end if;
            else
               Append (Current, S (I));
            end if;
            I := I + 1;
         end loop;
         if Current /= "" then
            Push;
         end if;
         return Parts;
      end Split;

      function Separator (Header, Line : String) return Boolean is
         Parts : constant Cells.Vector := Split (Line);
         use type Ada.Containers.Count_Type;
      begin
         Alignment.Clear;
         if Parts.Is_Empty or else Parts.Length /= Split (Header).Length then
            return False;
         end if;
         for Part of Parts loop
            declare
               S : constant String := To_String (Part);
               Left : constant Boolean := S /= "" and then S (1) = ':';
               Right : constant Boolean := S /= "" and then S (S'Last) = ':';
               First : constant Natural := (if Left then 2 else 1);
               Last : constant Natural := S'Last - Boolean'Pos (Right);
            begin
               if Last < First or else (for some K in First .. Last => S (K) /= '-') then
                  return False;
               end if;
               Alignment.Append (To_Unbounded_String
                 (if Left and Right then "center" elsif Right then "right"
                  elsif Left then "left" else ""));
            end;
         end loop;
         return True;
      end Separator;

      procedure Row (S, Tag : String) is
         Parts : constant Cells.Vector := Split (S);
      begin
         Emit ("<tr>");
         for I in 1 .. Alignment.Last_Index loop
            if Alignment (I) /= "" then
               Emit ("<" & Tag & " style=""text-align:" & To_String (Alignment (I)) & """>");
            else
               Emit ("<" & Tag & ">");
            end if;
            if I <= Parts.Last_Index then
               Emit (To_String (Parts (I)), Prose);
            end if;
            Emit ("</" & Tag & ">");
         end loop;
         Emit ("</tr>" & ASCII.LF);
      end Row;

      procedure End_Table is
      begin
         if In_Table then
            Emit ("</tbody></table>" & ASCII.LF);
            In_Table := False;
         end if;
      end End_Table;

      procedure End_Extensions is
      begin
         if In_Note then
            Emit ("</aside>" & ASCII.LF);
            In_Note := False;
         end if;
         if In_Definitions then
            Emit ("</dl>" & ASCII.LF);
            In_Definitions := False;
         end if;
      end End_Extensions;

      function Fence_Text (Raw : String) return String is
         P : Positive := Raw'First;
      begin
         for Q in 1 .. Quotes loop
            exit when P > Raw'Last or else Raw (P) /= '>';
            P := P + 1;
            if P <= Raw'Last and then Raw (P) = ' ' then
               P := P + 1;
            end if;
         end loop;
         for Space in 1 .. Fence_Indent loop
            exit when P > Raw'Last or else Raw (P) /= ' ';
            P := P + 1;
         end loop;
         return Raw (P .. Raw'Last);
      end Fence_Text;

      function Thematic (S : String) return Boolean is
         Count : Natural := 0;
      begin
         if S = "" or else S (S'First) not in '-' | '*' | '_' then
            return False;
         end if;
         for C of S loop
            if C = S (S'First) then
               Count := Count + 1;
            elsif C not in ' ' | ASCII.HT then
               return False;
            end if;
         end loop;
         return Count >= 3;
      end Thematic;

      -- Keep executable and diagram fences exact. Ordinary labels and
      -- captions are literal spans, outside the code copied by the reader.
      procedure Open_Fence (Info : String) is
         Split : Positive := Info'First;
         Caption : Unbounded_String;
         procedure Fail (Message : String) with No_Return is
         begin
            raise Data_Error with Path & ":" & Settings.Trim (Number'Image) & ": " & Message;
         end Fail;
      begin
         if Info = "mermaid" then
            Emit ("<pre class=""diagram""><code>");
            return;
         elsif Info = "sh,test" then
            if On_Test /= null then
               Test_Line := Number;
            end if;
            Emit ("<pre><code>");
            return;
         end if;
         if Ada.Strings.Fixed.Index (Info, "caption=") /= Info'First then
            while Split <= Info'Last and then Info (Split) not in ' ' | ASCII.HT loop
               Split := Split + 1;
            end loop;
         end if;
         declare
            Language : constant String := Info (Info'First .. Split - 1);
            Rest : constant String := Settings.Trim (Info (Split .. Info'Last));
         begin
            if Ada.Strings.Fixed.Index (Rest, "caption=") = 1 then
               if Language in "mermaid" | "sh,test" then
                  Fail ("place explanatory prose above " & Language & " fences");
               elsif Rest'Length < 10 or else Rest (9) /= '"' or else Rest (Rest'Last) /= '"'
                 or else Ada.Strings.Fixed.Index (Rest (10 .. Rest'Last - 1), """") /= 0
               then
                  Fail ("expected one quoted caption");
               end if;
               Caption := To_Unbounded_String (Rest (10 .. Rest'Last - 1));
               if Settings.Trim (To_String (Caption)) = "" then
                  Fail ("empty caption");
               end if;
            end if;

            if (Rest /= "" and then Caption = "") or else Info = ""
              or else (for some C of Language =>
                C not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '+' | '-' | '.' | '#')
            then
               Emit ("<pre><code>");
               return;
            end if;
            In_Figure := True;
            Emit ("<figure class=""listing""><figcaption>");
            if Language /= "" then
               Emit ("<span class=""language"">");
               Emit (Language_Name (Language), Literal);
               Emit ("</span>");
            end if;
            if Caption /= "" then
               Emit (To_String (Caption), Literal);
            end if;
            Emit ("</figcaption><pre><code>");
         end;
      end Open_Fence;

      procedure Close_Fence is
      begin
         Emit ("</code></pre>" & ASCII.LF);
         if In_Figure then
            Emit ("</figure>" & ASCII.LF);
            In_Figure := False;
         end if;
      end Close_Fence;

      procedure Parse (Raw : String; Line : Positive) is
         Offset, Count : Natural := 0;
      begin
         Number := Line;
         if In_Math then
            if Settings.Trim (Raw) = "\]" then
               Emit ("</div>");
               In_Math := False;
            else
               Emit (Raw & ASCII.LF, Literal);
            end if;
            return;
         end if;
         if Fence > 0 then
            declare
               S : constant String := Settings.Trim (Fence_Text (Raw));
               N : constant Natural := Run (S, 0, Marker);
            begin
               if N >= Fence and N = S'Length then
                  Close_Fence;
                  if Test_Line > 0 then
                     On_Test (Chapter, Test_Line, To_String (Script));
                     Script := Null_Unbounded_String;
                     Test_Line := 0;
                  end if;
                  Fence := 0;
               else
                  if Test_Line > 0 then
                     Append (Script, Fence_Text (Raw) & ASCII.LF);
                  end if;
                  Emit (Fence_Text (Raw) & ASCII.LF, Literal);
               end if;
            end;
            return;
         end if;

         if Depth = 0 and then Quotes = 0 and then not Paragraph
           and then not In_Note and then Details = 0
         then
            if Indented and then Settings.Trim (Raw) = "" then
               Blank_Lines := Blank_Lines + 1;
               return;
            elsif (Raw'Length > 0 and then Raw (Raw'First) = ASCII.HT)
              or else (Raw'Length >= 4 and then Raw (Raw'First .. Raw'First + 3) = "    ")
            then
               if not Indented then
                  End_Table;
                  End_Extensions;
                  Emit ("<pre><code>");
                  Indented := True;
               end if;
               for I in 1 .. Blank_Lines loop
                  Emit ("" & ASCII.LF, Literal);
               end loop;
               Blank_Lines := 0;
               Emit (Raw (Raw'First + (if Raw (Raw'First) = ASCII.HT then 1 else 4) .. Raw'Last)
                     & ASCII.LF, Literal);
               return;
            elsif Indented then
               Close_Fence;
               Indented := False;
               Blank_Lines := 0;
            end if;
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
            End_Extensions;
            End_Table;
         end if;
         Set_Quotes (Count);
         declare
            Start : constant Natural := Run (Raw, Offset, ' ');
            Indent : constant Natural := Start - Offset;
            S : constant String := Settings.Trim (Raw (Raw'First + Start .. Raw'Last));
            Level : constant Natural := Markdown.Heading_Level (S);
            Prefix : Natural := 0;
            Bullet : Character := '.';
            Tag : String (1 .. 2) := "ul";
         begin
            if In_Note then
               if S = "" then
                  return;
               elsif Indent >= 4 then
                  Emit ("<p>");
                  Emit (S, Prose);
                  Emit ("</p>");
                  return;
               end if;
               End_Extensions;
            end if;
            if Ada.Strings.Fixed.Index (S, ": ") = 1 and then
              (In_Definitions or else (Paragraph and then
               Result (Result.Last_Index - 1).Value = "<p>"))
            then
               if not In_Definitions then
                  Result.Replace_Element (Result.Last_Index - 1,
                    (Markup, Number, To_Unbounded_String ("<dl><dt>")));
                  Emit ("</dt>");
                  In_Definitions := True;
                  Paragraph := False;
               end if;
               Emit ("<dd>");
               Emit (S (3 .. S'Last), Prose);
               Emit ("</dd>");
               return;
            end if;
            End_Extensions;
            if Quotes > 0 and then S in "[!NOTE]" | "[!WARNING]" | "[!TIP]"
              | "[!CAUTION]" | "[!IMPORTANT]" | "[!DANGER]" | "[!EXPERIMENTAL]"
            then
               Finish;
               -- Annotate the innermost quote. A second marker at the
               -- same depth starts a sibling, even without a blank line.
               End_Table;
               while Depth > 0 loop
                  Pop;
               end loop;
               if Result.Last_Element.Form = Markup and then Result.Last_Element.Value = "<blockquote>" then
                  Result.Delete_Last;
               else
                  Emit ("</blockquote>");
               end if;
               Emit ("<blockquote data-alert=""" & S (3 .. S'Last - 1) & """>");
               Emit ("<strong class=""alert"">" & S (3 .. S'Last - 1) & "</strong>");
               return;
            end if;
            if Ada.Strings.Fixed.Index (S, "[^") = 1 and then Ada.Strings.Fixed.Index (S, "]:") > 3 then
               declare
                  Mid : constant Positive := Ada.Strings.Fixed.Index (S, "]:");
               begin
                  Finish;
                  End_Table;
                  while Depth > 0 loop
                     Pop;
                  end loop;
                  Emit (S (3 .. Mid - 1), Footnote);
                  Emit ("<p>");
                  Emit (Settings.Trim (S (Mid + 2 .. S'Last)), Prose);
                  Emit ("</p>");
                  In_Note := True;
                  return;
               end;
            end if;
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
              and then Separator (To_String (Result.Last_Element.Value), S)
            then
               declare
                  Header : constant String := To_String (Result.Last_Element.Value);
                  Header_Line : constant Positive := Result.Last_Element.Line;
               begin
                  Result.Delete_Last (2);
                  Paragraph := False;
                  Number := Header_Line;
                  Emit ("<table><thead>");
                  Row (Header, "th");
                  Number := Line;
                  Emit ("</thead><tbody>");
                  In_Table := True;
                  return;
               end;
            end if;
            if S = "" then
               Finish;
               return;
            end if;
            if Paragraph and then S (1) in '-' | '=' and then
              (for all C of S => C = S (1)) and then
              Result (Result.Last_Index - 1).Value = "<p>"
            then
               declare
                  Title : constant Token := Result.Last_Element;
               begin
                  Result.Delete_Last (2);
                  Paragraph := False;
                  Number := Title.Line;
                  Emit ((if S (1) = '=' then "# " else "## ") & To_String (Title.Value), Heading);
                  return;
               end;
            end if;
            if not Paragraph and then S (1) = '[' and then S'Length > 4
              and then S (2) /= '^' and then Ada.Strings.Fixed.Index (S, "]:") in 3 .. S'Last - 2
            then
               Emit (S, Reference_Definition);
               return;
            end if;
            if Thematic (S) then
               Finish;
               while Depth > 0 and then Indent <= Stack (Depth).Indent loop
                  Pop;
               end loop;
               Emit ("<hr>" & ASCII.LF);
               return;
            end if;
            if S'Length >= 2 and then S (1) in '-' | '*' | '+' and then S (2) = ' ' then
               Prefix := 2;
               Bullet := S (1);
            else
               for I in S'Range loop
                  exit when S (I) not in '0' .. '9';
                  if I <= 9 and then I + 2 <= S'Last and then S (I + 1 .. I + 2) in ". " | ") " then
                     Bullet := S (I + 1);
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
                 and then Stack (Depth).Bullet /= Bullet
               then
                  Pop;
               end if;
               if Depth = 0 or else Stack (Depth).Indent < Indent then
                  if Depth = Stack'Last then
                     raise Data_Error with Path & Number'Image & ": list nesting exceeds 64";
                  end if;
                  Depth := Depth + 1;
                  Stack (Depth) := (Indent, Tag, Bullet);
                  if Tag = "ol" and then S (1 .. Prefix - 2) /= "1" then
                     Emit ("<ol start=""" & S (1 .. Prefix - 2) & """>");
                  else
                     Emit ("<" & Tag & ">");
                  end if;
               else
                  Emit ("</li>");
               end if;
               Emit ("<li>");
               if Prefix + 4 <= S'Last and then S (Prefix + 1 .. Prefix + 4) in "[ ] " | "[x] " | "[X] " then
                  Emit (if S (Prefix + 2) = ' ' then "<input type=""checkbox"" disabled> "
                        else "<input type=""checkbox"" disabled checked> ");
                  Prefix := Prefix + 4;
               end if;
               Emit (S (Prefix + 1 .. S'Last), Prose);
               return;
            end if;
            while Depth > 0 and then Indent <= Stack (Depth).Indent loop
               Finish;
               Pop;
            end loop;
            if S (1) in '~' | '`' and then Run (S, 0, S (1)) >= 3 then
               Finish;
               Fence_Indent := Indent;
               Marker := S (1);
               Fence := Run (S, 0, Marker);
               Open_Fence (Settings.Trim (S (Fence + 1 .. S'Last)));
            elsif S = "\[" then
               Finish;
               Emit ("<div class=""math display"">");
               In_Math := True;
            elsif S = "<details>" and then Details < 32 then
               Finish;
               Details := Details + 1;
               Emit ("<details>");
            elsif S = "</details>" and then Details > 0 then
               Finish;
               Details := Details - 1;
               Emit ("</details>");
            elsif Details > 0 and then S'Length >= 19 and then
              S (1 .. 9) = "<summary>" and then S (S'Last - 9 .. S'Last) = "</summary>"
            then
               Finish;
               Emit ("<summary>");
               Emit (S (10 .. S'Last - 10), Prose);
               Emit ("</summary>");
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
      if Fence > 0 or Indented then
         Close_Fence;
      end if;
      End_Extensions;
      End_Table;
      Finish;
      Set_Quotes (0);
      while Depth > 0 loop
         Pop;
      end loop;
      if In_Math then
         Emit ("</div>");
      end if;
      for I in 1 .. Details loop
         Emit ("</details>");
      end loop;
      return Result;
   end Read;
end Blocks;
