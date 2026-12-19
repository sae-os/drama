with Scanner;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Text_IO;
with Chapters;
with Markdown;
with Settings;

package body Spans is
   use type Blocks.Kind;
   package Names is new Ada.Containers.Indefinite_Ordered_Sets (String);

   function Classify (URL : String) return URL_Kind is
      Lower : constant String := Ada.Characters.Handling.To_Lower (URL);
   begin
      if URL = "" or else URL (URL'First) in ' ' | '/'
        or else (for some C of URL => C < ' ' or C = '\')
      then
         return Unsafe;
      elsif Index (Lower, "https://") = Lower'First
        or else Index (Lower, "http://") = Lower'First
        or else Index (Lower, "mailto:") = Lower'First
      then
         return External;
      elsif Index (URL, ":") /= 0 then
         return Unsafe;
      end if;
      return Local;
   end Classify;

   function Destination (Source, URL : String) return String is
      Hash : constant Natural := Index (URL, "#");
      Stop : constant Natural := (if Hash = 0 then URL'Last else Hash - 1);
      Path : constant String := URL (URL'First .. Stop);
   begin
      if Path = "" then
         return Chapters.Page_Name (Source);
      end if;
      declare
         Target : constant String := Chapters.Resolve (Source, Path);
      begin
         if Target'Length > 3 and then Target (Target'Last - 2 .. Target'Last) = ".md" then
            return Chapters.Page_Name (Target);
         end if;
         return Target;
      end;
   exception
      when Ada.Text_IO.Data_Error => return "";
   end Destination;

   function Slug (Label : String) return String is
      Id : Unbounded_String;
   begin
      for C of Label loop
         case C is
            when 'A' .. 'Z' => Append (Id, Ada.Characters.Handling.To_Lower (C));
            when 'a' .. 'z' | '0' .. '9' | '_' | '-' | Character'Val (128) .. Character'Last =>
               Append (Id, C);
            when ' ' | ASCII.HT => Append (Id, '-');
            when others => null;
         end case;
      end loop;
      return To_String (Id);
   end Slug;

   function Parse (Document : Blocks.Tokens.Vector) return Lists.Vector is
      Result : Lists.Vector;
      Ids : Names.Set;
      Number : Positive := 1;

      procedure Emit (Form : Kind; Value : String; Label : String := "") is
      begin
         Result.Append (Span'(Form, Number, To_Unbounded_String (Value),
                              To_Unbounded_String (Label)));
      end Emit;

      package References is new Ada.Containers.Indefinite_Ordered_Maps (String, String);
      Targets : References.Map;

      function Key (S : String) return String is
        (Ada.Characters.Handling.To_Lower (Settings.Trim (S)));

      function Address (S : String) return String is
         Value : constant String := Settings.Trim (S);
         Space : constant Natural := Index (Value, " ");
      begin
         if Space > 0 then
            return Value (1 .. Space - 1);
         end if;
         return Value;
      end Address;

      function Word (C : Character) return Boolean is
        (C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | Character'Val (128) .. Character'Last);

      procedure Inline (S : String; Depth : Natural := 0) is
         I, Start : Positive := S'First;
         -- Cache the next closing delimiter across malformed openers.
         Bracket_End, Tag_End : Natural := 0;
         No_Brackets, No_Tags : Boolean := False;

         function Closing (From : Positive; Mark : Character; Position : in out Natural;
                           Exhausted : in out Boolean) return Natural is
         begin
            if not Exhausted and then Position < From then
               Position := Scanner.Find (S (From .. S'Last), Mark);
               Exhausted := Position = 0;
            end if;
            return Position;
         end Closing;


         procedure Flush is
         begin
            if Start < I then
               Emit (Literal, S (Start .. I - 1));
            end if;
         end Flush;

         procedure Advance (Next : Positive) is
         begin
            I := Next;
            Start := I;
         end Advance;

         procedure Bracket is
            Is_Image : constant Boolean := S (I) = '!';
            Left : constant Positive := I + (if Is_Image then 2 else 1);
            Mid : constant Natural := Closing (Left, ']', Bracket_End, No_Brackets);
            Last : Natural := Mid;
            URL : Unbounded_String;
         begin
            if Mid = 0 or else Index (S (Left .. Mid - 1), "[") /= 0 then
               I := I + 1;
               return;
            end if;
            if not Is_Image and then Mid > Left + 1 and then S (Left) = '^' then
               Flush;
               Emit (Markup, "<sup>");
               Emit (Link, "#fn-" & Slug (S (Left + 1 .. Mid - 1)), S (Left + 1 .. Mid - 1));
               Emit (Markup, "</sup>");
               Advance (Mid + 1);
               return;
            end if;
            if Mid < S'Last and then S (Mid + 1) = '(' then
               declare
                  Balance : Natural := 1;
               begin
                  Last := Mid + 2;
                  while Last <= S'Last loop
                     if S (Last) = '(' then
                        Balance := Balance + 1;
                     elsif S (Last) = ')' then
                        Balance := Balance - 1;
                        exit when Balance = 0;
                     end if;
                     Last := Last + 1;
                  end loop;
                  if Balance = 0 then
                     URL := To_Unbounded_String (Address (S (Mid + 2 .. Last - 1)));
                  end if;
               end;
            else
               declare
                  Name : Unbounded_String := To_Unbounded_String (Key (S (Left .. Mid - 1)));
               begin
                  if Mid < S'Last and then S (Mid + 1) = '[' then
                     Last := Index (S (Mid + 2 .. S'Last), "]");
                     if Last = 0 then
                        I := I + 1;
                        return;
                     elsif Last > Mid + 2 then
                        Name := To_Unbounded_String (Key (S (Mid + 2 .. Last - 1)));
                     end if;
                  end if;
                  if Targets.Contains (To_String (Name)) then
                     URL := To_Unbounded_String (Targets.Element (To_String (Name)));
                  end if;
               end;
            end if;
            if Length (URL) = 0 then
               I := I + 1;
            else
               Flush;
               Emit ((if Is_Image then Image else Link), To_String (URL), S (Left .. Mid - 1));
               Advance (Last + 1);
            end if;
         end Bracket;

         function Safe_Tag return Boolean is
            Last : constant Natural := Closing (I, '>', Tag_End, No_Tags);
         begin
            if Last = 0 or else Last - I > 8 or else S (I .. Last) not in
              "<sub>" | "</sub>" | "<sup>" | "</sup>" | "<kbd>" | "</kbd>" |
              "<mark>" | "</mark>" | "<br>" | "<br/>" | "<br />"
            then
               return False;
            end if;
            Flush;
            Emit (Markup, S (I .. Last));
            Advance (Last + 1);
            return True;
         end Safe_Tag;

         function Formula return Boolean is
            Display : constant Boolean := S (I + 1) = '[';
            Last : constant Natural := Index (S (I + 2 .. S'Last), (if Display then "\]" else "\)"));
         begin
            if Last = 0 then
               return False;
            end if;
            Flush;
            Emit (Markup, (if Display then "<span class=""math display"">" else "<span class=""math"">"));
            Emit (Literal, S (I + 2 .. Last - 1));
            Emit (Markup, "</span>");
            Advance (Last + 2);
            return True;
         end Formula;

         function Auto_Link return Boolean is
            Angle : constant Boolean := S (I) = '<';
            First : constant Positive := I + Boolean'Pos (Angle);
            Stop : Positive := First;
         begin
            if Angle and then (No_Tags or else Tag_End > I + 512) then
               return False;
            end if;
            if not Angle and then I > S'First and then Word (S (I - 1)) then
               return False;
            end if;
            if not Angle and then (I + 6 > S'Last or else S (I .. I + 3) /= "http") then
               return False;
            end if;
            while Stop <= S'Last and then S (Stop) not in ' ' | ASCII.HT | '<' | '>' loop
               Stop := Stop + 1;
            end loop;
            if Angle then
               if Stop > S'Last or else S (Stop) /= '>' then
                  return False;
               end if;
            else
               while Stop > First and then S (Stop - 1) in ',' | '.' | '!' | '?' | ';' | ')' loop
                  Stop := Stop - 1;
               end loop;
            end if;
            declare
               Label : constant String := S (First .. Stop - 1);
               Mail : constant Boolean := Angle and then Index (Label, "@") > First
                 and then Index (Label, ".") /= 0 and then Index (Label, ":") = 0;
               URL : constant String := (if Mail then "mailto:" & Label else Label);
            begin
               if Classify (URL) /= External then
                  return False;
               end if;
               Flush;
               Emit (Link, URL, Label);
               Advance (Stop + Boolean'Pos (Angle));
               return True;
            end;
         end Auto_Link;

         procedure Delimited is
            C : constant Character := S (I);
            Code : constant Boolean := C = '`';
            First : constant Positive := S'First + Scanner.Run (S, I - S'First, C);
            Width : constant Positive := First - I;
            J : Positive := First;
            Last : Natural := 0;
            function Inside_Word (A, B : Positive) return Boolean is
              (C = '_' and then A > S'First and then B <= S'Last
               and then Word (S (A - 1)) and then Word (S (B)));
         begin
            if (C in '~' | '^' and Width > (if C = '^' then 1 else 2)) or else First > S'Last or else
              (not Code and then (Width > 3 or else S (First) in ' ' | ASCII.HT
               or else Inside_Word (I, First)))
            then
               I := First;
               return;
            end if;
            while J <= S'Last loop
               if not Code and then S (J) = '\' and then J < S'Last then
                  J := J + 2;
               elsif S (J) = C then
                  declare
                     Next : constant Positive := S'First + Scanner.Run (S, J - S'First, C);
                  begin
                     if Next - J = Width and then
                       (Code or else (S (J - 1) not in ' ' | ASCII.HT and then not Inside_Word (J, Next)))
                     then
                        Last := J;
                        exit;
                     end if;
                     J := Next;
                  end;
               else
                  J := J + 1;
               end if;
            end loop;
            if Last = 0 then
               I := First;
               return;
            end if;
            Flush;
            if Code then
               Emit (Markup, "<code>");
               if S (First) = ' ' and then S (Last - 1) = ' '
                 and then (for some K in First .. Last - 1 => S (K) /= ' ')
               then
                  Emit (Literal, S (First + 1 .. Last - 2));
               else
                  Emit (Literal, S (First .. Last - 1));
               end if;
               Emit (Markup, "</code>");
            else
               Emit (Markup, (if C = '^' then "<sup>" elsif C = '~' and Width = 1 then "<sub>"
                              elsif C = '~' then "<del>" else (case Width is
                  when 1 => "<em>", when 2 => "<strong>", when others => "<em><strong>")));
               Inline (S (First .. Last - 1), Depth + 1);
               Emit (Markup, (if C = '^' then "</sup>" elsif C = '~' and Width = 1 then "</sub>"
                              elsif C = '~' then "</del>" else (case Width is
                  when 1 => "</em>", when 2 => "</strong>", when others => "</strong></em>")));
            end if;
            Advance (Last + Width);
         end Delimited;
      begin
         if Depth = 32 then
            Emit (Literal, S);
            return;
         end if;
         while I <= S'Last loop
            if S (I) = '<' and then Safe_Tag then
               null;
            elsif S (I) = '\' and then I < S'Last and then S (I + 1) in '[' | '(' and then Formula then
               null;
            elsif S (I) = '\' and then I < S'Last
              and then S (I + 1) in '!' .. '/' | ':' .. '@' | '[' .. '`' | '{' .. '~'
            then
               Flush;
               Emit (Literal, S (I + 1 .. I + 1));
               Advance (I + 2);
            elsif S (I) = '[' or else
              (S (I) = '!' and then I < S'Last and then S (I + 1) = '[')
            then
               Bracket;
            elsif S (I) in '<' | 'h' and then Auto_Link then
               null;
            elsif S (I) in '*' | '_' | '`' | '~' | '^' then
               Delimited;
            else
               I := I + 1;
            end if;
         end loop;
         Flush;
      end Inline;

      procedure Heading (S : String) is
         Level : constant Natural := Markdown.Heading_Level (S);
         Tag : constant String := "h" & Settings.Trim (Level'Image);
         Label : constant String := S (S'First + Level + 1 .. S'Last);
         Base : constant String := Slug (Label);
         Id : Unbounded_String := To_Unbounded_String (Base);
         N : Natural := 0;
      begin
         -- Reserve the reader UI identifiers for navigation and search.
         if Id = "search" or Id = "results" or Id = "drama-main" then
            Id := Id & "-1";
         end if;
         while Ids.Contains (To_String (Id)) loop
            N := N + 1;
            Id := To_Unbounded_String (Base & "-" & Settings.Trim (N'Image));
         end loop;
         Ids.Insert (To_String (Id));
         Emit (Anchor, To_String (Id), Tag);
         Inline (Label);
         Emit (Markup, "</" & Tag & ">" & ASCII.LF);
      end Heading;
   begin
      for Node of Document loop
         if Node.Form = Blocks.Footnote then
            Ids.Include ("fn-" & Slug (To_String (Node.Value)));
         elsif Node.Form = Blocks.Reference_Definition then
            declare
               S : constant String := To_String (Node.Value);
               Mid : constant Natural := Index (S, "]:");
            begin
               if not Targets.Contains (Key (S (2 .. Mid - 1))) then
                  Targets.Include (Key (S (2 .. Mid - 1)), Address (S (Mid + 2 .. S'Last)));
               end if;
            end;
         end if;
      end loop;
      for Node of Document loop
         Number := Node.Line;
         case Node.Form is
            when Blocks.Prose => Inline (To_String (Node.Value));
            when Blocks.Reference_Definition => null;
            when Blocks.Footnote =>
               Emit (Anchor, "fn-" & Slug (To_String (Node.Value)), "aside");
               Emit (Literal, To_String (Node.Value));
            when Blocks.Heading => Heading (To_String (Node.Value));
            when Blocks.Markup => Emit (Markup, To_String (Node.Value));
            when Blocks.Literal => Emit (Literal, To_String (Node.Value));
         end case;
      end loop;
      return Result;
   end Parse;
end Spans;
