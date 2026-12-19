with Ada.Characters.Handling;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Text_IO;
with Chapters;
with Markdown;
with Settings;

package body Spans is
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

      procedure Inline (S : String; Depth : Natural := 0) is
         I, Start : Positive := S'First;
         Last, Mid : Natural;
         procedure Flush is
         begin
            if Start < I then
               Emit (Literal, S (Start .. I - 1));
            end if;
         end Flush;
      begin
         if Depth = 32 then
            Emit (Literal, S);
            return;
         end if;
         while I <= S'Last loop
            if S (I) = '[' or else
              (S (I) = '!' and then I < S'Last and then S (I + 1) = '[')
            then
               declare
                  Is_Image : constant Boolean := S (I) = '!';
                  Left : constant Positive := I + (if Is_Image then 2 else 1);
               begin
                  Mid := Index (S (Left .. S'Last), "](");
                  if Mid /= 0 and then Index (S (Left .. Mid - 1), "[") = 0 then
                     Last := Index (S (Mid + 2 .. S'Last), ")");
                     if Last /= 0 then
                        Flush;
                        Emit ((if Is_Image then Image else Link),
                              S (Mid + 2 .. Last - 1), S (Left .. Mid - 1));
                        I := Last + 1;
                        Start := I;
                     else
                        I := I + 1;
                     end if;
                  else
                     I := I + 1;
                  end if;
               end;
            elsif S (I) in '*' | '_' | '`' then
               declare
                  Code : constant Boolean := S (I) = '`';
                  Width : constant Positive :=
                    (if not Code and then I < S'Last and then S (I + 1) = S (I) then 2 else 1);
                  Tag : constant String := (if Code then "code" elsif Width = 2 then "strong" else "em");
               begin
                  Last := Index (S (I + Width .. S'Last), S (I .. I + Width - 1));
                  if Last > I + Width then
                     Flush;
                     Emit (Markup, "<" & Tag & ">");
                     if Code then
                        Emit (Literal, S (I + Width .. Last - 1));
                     else
                        Inline (S (I + Width .. Last - 1), Depth + 1);
                     end if;
                     Emit (Markup, "</" & Tag & ">");
                     I := Last + Width;
                     Start := I;
                  else
                     I := I + Width;
                  end if;
               end;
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
         Number := Node.Line;
         case Node.Form is
            when Blocks.Prose => Inline (To_String (Node.Value));
            when Blocks.Heading => Heading (To_String (Node.Value));
            when Blocks.Markup => Emit (Markup, To_String (Node.Value));
            when Blocks.Literal => Emit (Literal, To_String (Node.Value));
         end case;
      end loop;
      return Result;
   end Parse;
end Spans;
