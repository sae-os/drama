with Source_Line;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;
with Ada.Containers.Indefinite_Ordered_Sets;
with GNAT.OS_Lib;
with Settings;

package body Chapters is
   package Names is new Ada.Containers.Indefinite_Ordered_Sets (String);

   procedure Advance (Contents : Lists.Vector; Index : Positive; State : in out Location) is
      Node : Item renames Contents (Index);
      Offset : constant Natural :=
        (if not State.Trail.Is_Empty and then State.Trail.First_Element.Form = Part then 1 else 0);
   begin
      if not State.Trail.Is_Empty and then State.Trail.Last_Element.Form = Chapter then
         State.Previous := State.Trail.Last_Element.Page;
      end if;
      if Node.Form = Part then
         State.Trail.Clear;
      else
         while State.Trail.Last_Index > Offset + Node.Depth loop
            State.Trail.Delete_Last;
         end loop;
      end if;
      State.Trail.Append (Node);
      if Node.Form = Chapter then
         State.Following := Null_Unbounded_String;
         for I in Index + 1 .. Contents.Last_Index loop
            if Contents (I).Form = Chapter then
               State.Following := Contents (I).Page;
               exit;
            end if;
         end loop;
      end if;
   end Advance;

   function Page_Name (Source : String) return String is
      Slash : constant Natural := Index (Source, "/", Ada.Strings.Backward);
      Base : constant Natural := (if Slash = 0 then Source'First - 1 else Slash);
   begin
      if Source (Base + 1 .. Source'Last) = "README.md" then
         return Source (Source'First .. Base) & "index.html";
      elsif Source'Length <= 3 or else Source (Source'Last - 2 .. Source'Last) /= ".md" then
         raise Data_Error with "expected .md chapter: " & Source;
      end if;
      return Source (Source'First .. Source'Last - 3) & ".html";
   end Page_Name;

   function Relative (From_Page, Target : String) return String is
      Prefix : Unbounded_String;
   begin
      for C of From_Page loop
         if C = '/' then
            Append (Prefix, "../");
         end if;
      end loop;
      return To_String (Prefix) & Target;
   end Relative;

   --  Resolve dot steps lexically, never allowing a step above the book.
   function Resolve (Source, Link : String) return String is
      Slash : constant Natural := Index (Source, "/", Ada.Strings.Backward);
      Base : constant Natural := (if Slash = 0 then Source'First - 1 else Slash);
      Path : Unbounded_String := To_Unbounded_String (Source (Source'First .. Base));
      Start : Positive := Link'First;
   begin
      for I in Link'Range loop
         if Link (I) = '/' then
            declare
               Step : constant String := Link (Start .. I - 1);
            begin
               if Step = ".." then
                  if Length (Path) = 0 then
                     raise Data_Error with "link outside source: " & Link;
                  end if;
                  Delete (Path, Length (Path), Length (Path));
                  Delete (Path, Index (Path, "/", Ada.Strings.Backward) + 1, Length (Path));
               elsif Step = "" then
                  raise Data_Error with "invalid link: " & Link;
               elsif Step /= "." then
                  Append (Path, Step & "/");
               end if;
            end;
            Start := I + 1;
         end if;
      end loop;
      return To_String (Path) & Link (Start .. Link'Last);
   end Resolve;

   function Read
     (Root : String;
      Missing : access procedure (Line : Positive; Path : String) := null)
      return Lists.Vector is
      File : File_Type;
      Result : Lists.Vector;
      Outputs : Names.Set;
      Number, Depth : Natural := 0;
      Indents : array (0 .. 128) of Natural := (others => 0);
      Has_Parent : Boolean := False;

      procedure Fail (Why : String) is
      begin
         raise Data_Error with "SUMMARY.md:" & Number'Image & ": " & Why;
      end Fail;

      procedure Parse (Raw : String) is
         Line : constant String := Settings.Trim (Raw);
         Left : constant Natural := Index (Line, "[");
         Mid : constant Natural := Index (Line, "](");
         Indent : Natural := 0;
      begin
         if Line = "" or else Line = "---" then
            return;
         elsif Index (Line, "# ") = 1 then
            Depth := 0;
            Has_Parent := False;
            if Left = 3 and then Mid > Left then
               if Mid = Left + 1 or else Line (Line'Last) /= ')' then
                  Fail ("expected # [title](chapter.md#section)");
               end if;
               declare
                  Label : constant String := Settings.Trim (Line (Left + 1 .. Mid - 1));
                  URL : constant String := Settings.Trim (Line (Mid + 2 .. Line'Last - 1));
                  Hash : constant Natural := Index (URL, "#");
                  Last : constant Natural := (if Hash = 0 then URL'Last else Hash - 1);
               begin
                  if Label = "" or else Last < 4 or else URL (Last - 2 .. Last) /= ".md"
                    or else Hash = URL'Last or else Index (URL, ":") /= 0
                    or else Index (URL, "?") /= 0 or else Index (URL, "\") /= 0
                  then
                     Fail ("invalid category link: " & URL);
                  end if;
                  declare
                     Path : constant String := Resolve ("SUMMARY.md", URL (1 .. Last));
                     Dest : constant String := Page_Name (Path) & URL (Last + 1 .. URL'Last);
                  begin
                     Result.Append (Item'(Part, 0, Number, To_Unbounded_String (Label),
                                          To_Unbounded_String (Path), To_Unbounded_String (Dest)));
                  end;
               end;
            elsif Line /= "# Summary" and then Line /= "# Table of Contents" then
               Result.Append (Item'(Part, 0, Number, To_Unbounded_String (Line (3 .. Line'Last)),
                                    Null_Unbounded_String, Null_Unbounded_String));
            end if;
            return;
         elsif Left = 0 or else Mid <= Left + 1 or else Line (Line'Last) /= ')'
           or else Settings.Trim (Line (1 .. Left - 1)) not in "" | "-" | "*" | "+"
         then
            Fail ("expected [title](chapter.md)");
         end if;
         for C of Raw loop
            exit when C not in ' ' | ASCII.HT;
            Indent := Indent + (if C = ASCII.HT then 4 else 1);
         end loop;
         if Indent > Indents (Depth) then
            if not Has_Parent or Depth = Indents'Last then
               Fail ("invalid nesting");
            end if;
            Depth := Depth + 1;
            Indents (Depth) := Indent;
         else
            while Depth > 0 and then Indent < Indents (Depth) loop
               Depth := Depth - 1;
            end loop;
            if Indents (Depth) /= Indent then
               Fail ("inconsistent indentation");
            end if;
         end if;
         Has_Parent := True;
         declare
            Label : constant Unbounded_String := To_Unbounded_String (Line (Left + 1 .. Mid - 1));
            Link : constant String := Settings.Trim (Line (Mid + 2 .. Line'Last - 1));
         begin
            if Link = "" then
               Result.Append (Item'(Draft, Depth, Number, Label, Null_Unbounded_String, Null_Unbounded_String));
               return;
            end if;
            declare
               Path : constant String := Resolve ("SUMMARY.md", Link);
               Page : constant String := Page_Name (Path);
            begin
               if Index (Path, ":") /= 0 or else Index (Path, "#") /= 0
                 or else Index (Path, "?") /= 0
               then
                  Fail ("invalid chapter URL: " & Path);
               end if;
               Settings.Validate (Root & "/" & Path);
               if not GNAT.OS_Lib.Is_Regular_File (Root & "/" & Path) then
                  if Missing /= null then
                     Missing (Number, Path);
                     return;
                  end if;
                  Fail ("missing chapter: " & Path);
               elsif Outputs.Contains (Page) or else (Page = "index.html" and not Outputs.Is_Empty) then
                  Fail ("duplicate output: " & Page);
               end if;
               Outputs.Insert (Page);
               Result.Append (Item'(Chapter, Depth, Number, Label, To_Unbounded_String (Path),
                                    To_Unbounded_String (Page)));
            end;
         end;
      end Parse;
   begin
      Settings.Validate (Root & "/SUMMARY.md");
      Open (File, In_File, Root & "/SUMMARY.md");
      while not End_Of_File (File) loop
         Number := Number + 1;
         Parse (Source_Line (File));
      end loop;
      Close (File);
      if Outputs.Is_Empty then
         Fail ("no published chapters");
      end if;
      return Result;
   end Read;
end Chapters;
