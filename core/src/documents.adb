with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with Blocks;
with Includes;
with GNAT.OS_Lib;
with Settings;

package body Documents is
   use type Chapters.Kind;
   use type Spans.Kind;
   package Names is new Ada.Containers.Indefinite_Ordered_Sets (String);

   function Load (Root : String; Contents : Chapters.Lists.Vector) return Pages.Map is
      Result : Pages.Map;
      --  Only index landing pages referenced by linked parts. A part may
      --  precede its target or share that target with many other parts.
      Targets, Published, Anchors : Names.Set;
   begin
      for Node of Contents loop
         if Node.Form = Chapters.Part and then Node.Source /= "" then
            Targets.Include (To_String (Node.Source));
         end if;
      end loop;
      for Node of Contents loop
         if Node.Form = Chapters.Chapter then
            Result.Insert (To_String (Node.Page), Spans.Parse
              (Blocks.Read (Root, To_String (Node.Source))));
            if Targets.Contains (To_String (Node.Source)) then
               Published.Include (To_String (Node.Source));
               for Span of Result (To_String (Node.Page)) loop
                  if Span.Form = Spans.Anchor then
                     Anchors.Include (To_String (Node.Page & "#" & Span.Value));
                  end if;
               end loop;
            end if;
         end if;
      end loop;
      for Node of Contents loop
         if Node.Form = Chapters.Part and then Node.Source /= "" then
            if not Published.Contains (To_String (Node.Source)) then
               raise Data_Error with "SUMMARY.md:" & Node.Line'Image
                 & ": missing category chapter: " & To_String (Node.Source);
            elsif Index (Node.Page, "#") /= 0 and then not Anchors.Contains (To_String (Node.Page)) then
               raise Data_Error with "SUMMARY.md:" & Node.Line'Image
                 & ": missing category anchor: " & To_String (Node.Page);
            end if;
         end if;
      end loop;
      return Result;
   end Load;

   procedure Check (Root : String; Not_Found : String := "") is
      Errors : Natural := 0;
      Anchors, Sources : Names.Set;
      First : Unbounded_String;

      procedure Report (Path : String; Line : Positive; Message : String) is
      begin
         Errors := Errors + 1;
         Put_Line (Standard_Error, Root & "/" & Path & ":" &
                   Settings.Trim (Line'Image) & ": " & Message);
      end Report;

      procedure Missing (Line : Positive; Path : String) is
      begin
         Report ("SUMMARY.md", Line, "missing chapter: " & Path);
      end Missing;

      Contents : constant Chapters.Lists.Vector := Chapters.Read (Root, Missing'Access);
      Book : constant Pages.Map := Load (Root, Contents);

      function Asset (Path : String) return Boolean is
      begin
         Settings.Validate (Root & "/" & Path);
         return GNAT.OS_Lib.Is_Regular_File (Root & "/" & Path);
      exception
         when Use_Error => return False;
      end Asset;

      procedure Validate (Source : String; Node : Spans.Span) is
         URL : constant String := To_String (Node.Value);
         Hash : constant Natural := Ada.Strings.Fixed.Index (URL, "#");
         Last : constant Natural := (if Hash = 0 then URL'Last else Hash - 1);
         Is_MD : constant Boolean := Last >= 3 and then URL (Last - 2 .. Last) = ".md";
      begin
         case Spans.Classify (URL) is
            when Spans.External => return;
            when Spans.Unsafe =>
               Report (Source, Node.Line, "unsupported URL: " & URL);
               return;
            when Spans.Local => null;
         end case;
         declare
            Target : constant String := Spans.Destination (Source, URL);
            Page : constant String :=
              (if Target = "index.html" and not Is_MD then To_String (First) else Target);
         begin
            if Page = "" then
               Report (Source, Node.Line, "invalid target: " & URL);
            elsif Is_MD and then not Sources.Contains
              (Chapters.Resolve (Source, URL (1 .. Last)))
            then
               Report (Source, Node.Line, "missing chapter: " & URL);
            elsif Book.Contains (Page) then
               if Hash /= 0 and then Hash < URL'Last
                 and then not Anchors.Contains (Page & URL (Hash .. URL'Last))
               then
                  Report (Source, Node.Line, "missing anchor: " & URL);
               end if;
            elsif Is_MD then
               Report (Source, Node.Line, "missing chapter: " & URL);
            elsif not Asset (Target) then
               Report (Source, Node.Line, "missing asset: " & URL);
            end if;
         end;
      end Validate;
   begin
      -- Collect every heading before checking forward references.
      for Node of Contents loop
         if Node.Form = Chapters.Chapter then
            declare
               Meta : constant Includes.Metadata :=
                 Includes.Read_Metadata (Root, To_String (Node.Source));
               pragma Unreferenced (Meta);
            begin
               null;
            end;
            Sources.Insert (To_String (Node.Source));
            if First = "" then
               First := Node.Page;
            end if;
            for Part of Book (To_String (Node.Page)) loop
               if Part.Form = Spans.Anchor then
                  Anchors.Include (To_String (Node.Page & "#" & Part.Value));
               end if;
            end loop;
         end if;
      end loop;
      for Node of Contents loop
         if Node.Form = Chapters.Chapter then
            for Part of Book (To_String (Node.Page)) loop
               if Part.Form in Spans.Link | Spans.Image then
                  Validate (To_String (Node.Source), Part);
               end if;
            end loop;
         end if;
      end loop;
      if Not_Found /= "" then
         if Book.Contains ("404.html") then
            Report (Not_Found, 1, "404.html conflicts with an existing chapter");
         elsif not GNAT.OS_Lib.Is_Regular_File (Root & "/" & Not_Found) then
            Report (Not_Found, 1, "missing not-found page: " & Not_Found);
         else
            declare
               Meta : constant Includes.Metadata := Includes.Read_Metadata (Root, Not_Found);
               pragma Unreferenced (Meta);
               Doc : constant Spans.Lists.Vector := Spans.Parse (Blocks.Read (Root, Not_Found));
            begin
               for Part of Doc loop
                  if Part.Form in Spans.Link | Spans.Image then
                     Validate (Not_Found, Part);
                  end if;
               end loop;
            end;
         end if;
      end if;
      if Errors /= 0 then
         raise Data_Error with Settings.Trim (Errors'Image) & " errors";
      end if;
   end Check;
end Documents;
