with Source_Line;
with Web_Links;
with Ada.Text_IO; use Ada.Text_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with GNAT.OS_Lib;

package body Settings is
   Space : constant Ada.Strings.Maps.Character_Set :=
     Ada.Strings.Maps.To_Set (" " & ASCII.HT & ASCII.CR);

   function Trim (S : String) return String is
     (Ada.Strings.Fixed.Trim (S, Space, Space));

   function Valid_Date (S : String) return Boolean is
      D : constant String (1 .. S'Length) := S;
      Days : array (1 .. 12) of Positive := (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);
      Year, Month, Day : Natural;
   begin
      if D'Length /= 10 then
         return False;
      end if;
      for I in D'Range loop
         if (if I in 5 | 8 then D (I) /= '-' else D (I) not in '0' .. '9') then
            return False;
         end if;
      end loop;
      Year := Natural'Value (D (1 .. 4));
      Month := Natural'Value (D (6 .. 7));
      Day := Natural'Value (D (9 .. 10));
      if Year mod 4 = 0 and (Year mod 100 /= 0 or Year mod 400 = 0) then
         Days (2) := 29;
      end if;
      return Year > 0 and then Month in Days'Range and then Day in 1 .. Days (Month);
   end Valid_Date;

   procedure Validate (Path : String) is
      Start : Positive := Path'First;

      procedure Check (Last : Natural) is
      begin
         if Path (Start .. Last) in "" | "." | ".."
           or else GNAT.OS_Lib.Is_Symbolic_Link (Path (Path'First .. Last))
         then
            raise Use_Error with "unsafe or linked path: " & Path;
         end if;
      end Check;
   begin
      for I in Path'Range loop
         if Path (I) = '/' then
            Check (I - 1);
            Start := I + 1;
         elsif Path (I) = '\' or else Path (I) < ' ' then
            raise Use_Error with "invalid path: " & Path;
         end if;
      end loop;
      Check (Path'Last);
   end Validate;

   function Load (Output_Override : String := "") return Config is
      File : File_Type;
      Result : Config;
      Section : Unbounded_String;
      Number : Natural := 0;
      Fuzzy_Set, Suggestions_Set, Max_Results_Set : Boolean := False;
      Palette_Set, Accent_Set, Metadata_Set, Updated_Set : Boolean := False;
      Allow_Palette_Set, Allow_Font_Size_Set, Allow_Width_Set : Boolean := False;
      Numbering_Set, Layout_Set, Label_Set, Link_Set, Footer_Set : Boolean := False;
      URL_Set, Branch_Set, Prefix_Set, Revision_Set : Boolean := False;
      Not_Found_Set : Boolean := False;
      Theme_Set, Title_Set, Source_Set, Output_Set : Boolean := False;

      function Name (F : Field) return String is
        (case F is
           when Base_URL => "base-url",
           when Description => "description",
           when Author => "author",
           when Author_Type => "author-type",
           when Language => "language",
           when Title_Template => "title-template",
           when Theme_Color => "theme-color",
           when Robots => "robots",
           when Json_LD => "json-ld",
           when Open_Graph => "open-graph",
           when X_Card => "x-card",
           when Image => "image",
           when Image_Alt => "image-alt",
           when Locale => "locale",
           when Sitemap => "sitemap",
           when Robots_Txt => "robots-txt",
           when Generate => "generate",
           when Background => "background",
           when Foreground => "foreground",
           when Accent => "accent",
           when Logo => "logo",
           when Watermark => "watermark",
           when Watermark_Opacity => "watermark-opacity");
      Seen_Option : array (Field) of Boolean := (others => False);
      function Group_Name (F : Field) return String is
        (case F is
            when Base_URL .. Json_LD => "metadata",
            when Open_Graph .. Locale => "social",
            when Sitemap .. Robots_Txt => "discovery",
            when others => "social.images");

      procedure Fail (Reason : String) is
      begin
         raise Data_Error with "book.toml:" & Number'Image & ": " & Reason;
      end Fail;

      procedure Parse (Line : String) is
         Eq : constant Natural := Ada.Strings.Fixed.Index (Line, "=");
      begin
         if Line = "" or else Line (Line'First) = '#' then
            return;
         elsif Line (Line'First) = '[' then
            declare
               Last : constant Natural := Ada.Strings.Fixed.Index (Line, "]");
            begin
               if Last < 3 then
                  Fail ("invalid section");
               end if;
               Section := To_Unbounded_String (Trim (Line (Line'First + 1 .. Last - 1)));
               return;
            end;
         elsif Eq < 2 then
            Fail ("expected key = value");
         end if;

         declare
            Key : constant String := Trim (Line (Line'First .. Eq - 1));
            Value : constant String := Trim (Line (Eq + 1 .. Line'Last));

            procedure Assign (Field : out Unbounded_String; Seen : in out Boolean) is
            begin
               if Seen then
                  Fail ("duplicate " & Key);
               elsif Value'Length < 2 or else Value (1) not in '"' | ''' then
                  Fail ("expected quoted " & Key);
               end if;
               for I in 2 .. Value'Last loop
                  if Value (I) = Value (1) then
                     declare
                        Tail : constant String := Trim (Value (I + 1 .. Value'Last));
                     begin
                        if Tail /= "" and then Tail (1) /= '#' then
                           Fail ("unexpected text after " & Key);
                        end if;
                     end;
                     Field := To_Unbounded_String (Value (2 .. I - 1));
                     Seen := True;
                     return;
                  elsif Value (I) = '\' and then Value (1) = '"' then
                     Fail ("escaped strings unsupported");
                  end if;
               end loop;
               Fail ("unterminated " & Key);
            end Assign;

            procedure Toggle (Field : out Boolean; Seen : in out Boolean) is
               Value : Unbounded_String;
            begin
               Assign (Value, Seen);
               if Value /= "on" and Value /= "off" then
                  Fail (Key & " must be on or off");
               end if;
               Field := Value = "on";
            end Toggle;
         begin
            if Section = "search" then
               declare
                  V : constant String := Trim
                    (Value (1 .. Ada.Strings.Fixed.Index (Value & "#", "#") - 1));
                  procedure Flag (Target, Seen : in out Boolean) is
                  begin
                     if Seen then
                        Fail ("duplicate " & Key);
                     elsif V not in "true" | "false" then
                        Fail (Key & " must be true or false");
                     end if;
                     Target := V = "true";
                     Seen := True;
                  end Flag;
               begin
                  if Key = "fuzzy" then
                     Flag (Result.Fuzzy, Fuzzy_Set);
                  elsif Key = "suggestions" then
                     Flag (Result.Suggestions, Suggestions_Set);
                  elsif Key = "max-results" then
                     if Max_Results_Set then
                        Fail ("duplicate " & Key);
                     elsif V'Length not in 1 .. 3 or else V (1) = '0'
                       or else (for some C of V => C not in '0' .. '9')
                       or else Natural'Value (V) > 100
                     then
                        Fail ("max-results must be between 1 and 100");
                     end if;
                     Result.Max_Results := Positive'Value (V);
                     Max_Results_Set := True;
                  else
                     Fail ("unknown search key " & Key);
                  end if;
               end;
            elsif To_String (Section) in "metadata" | "social" | "social.images" | "discovery" then
               for F in Field loop
                  if Section = Group_Name (F) and then Key = Name (F) then
                     if F = Watermark_Opacity and then Value'Length > 0
                       and then Value (1) in '0' .. '9'
                     then
                        if Seen_Option (F) then
                           Fail ("duplicate " & Key);
                        end if;
                        Result.Head (F) := To_Unbounded_String
                          (Trim (Value (1 .. Ada.Strings.Fixed.Index (Value & "#", "#") - 1)));
                        Seen_Option (F) := True;
                     else
                        Assign (Result.Head (F), Seen_Option (F));
                     end if;
                     declare
                        V : constant String := To_String (Result.Head (F));
                     begin
                        if Trim (V) = "" or else (for some C of V => C < ' ') then
                           Fail ("invalid " & Key);
                        elsif F in Json_LD | Open_Graph | Sitemap | Robots_Txt | Generate
                          and then V not in "on" | "off"
                        then
                           Fail (Key & " must be on or off");
                        elsif F = Watermark and then V not in "original" | "accent" | "off" then
                           Fail ("expected original, accent or off for watermark");
                        elsif F = Watermark_Opacity and then
                          (V'Length > 3 or else (for some C of V => C not in '0' .. '9')
                           or else Natural'Value (V) > 100)
                        then
                           Fail ("watermark-opacity must be an integer from 0 to 100");
                        elsif F = Author_Type and then V not in "Person" | "Organization" then
                           Fail ("expected Person or Organization");
                        elsif F = X_Card and then V not in "off" | "summary" | "summary_large_image" then
                           Fail ("invalid x-card");
                        elsif F = Base_URL then
                           if not Web_Links.Valid_URL (V) or else Ada.Strings.Fixed.Index (V, "//", 9) > 0 then
                              Fail ("expected an absolute HTTPS base-url");
                           elsif V (V'Last) /= '/' then
                              Append (Result.Head (F), '/');
                           end if;
                        elsif F in Theme_Color | Background | Foreground | Accent then
                           if V'Length /= 7 or else V (1) /= '#' or else
                             (for some C of V (2 .. 7) => C not in '0' .. '9' | 'a' .. 'f' | 'A' .. 'F')
                           then
                              Fail ("expected #RRGGBB for " & Key);
                           end if;
                        elsif F in Image | Logo and then not Web_Links.Valid_Path (V) then
                           Fail ("invalid asset path");
                        elsif F = Language and then
                          (for some C of V => C not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-')
                        then
                           Fail ("invalid language");
                        end if;
                     end;
                     return;
                  end if;
               end loop;
               Fail ("unknown " & To_String (Section) & " setting: " & Key);
            elsif Section = "book" and Key = "title" then
               Assign (Result.Title, Title_Set);
            elsif Section = "book" and Key = "src" then
               Assign (Result.Source, Source_Set);
            elsif Section = "build" and Key = "build-dir" then
               Assign (Result.Output, Output_Set);
            elsif Section = "reader" then
               if Key = "section-numbering" then
                  Toggle (Result.Section_Numbering, Numbering_Set);
               elsif Key = "palette" then
                  Assign (Result.Palette, Palette_Set);
                  if To_String (Result.Palette) not in "system" | "light" | "dark" | "black" then
                     Fail ("palette must be system, light, dark or black");
                  end if;
               elsif Key = "can_customize_accent_color" then
                  Toggle (Result.Can_Customize_Accent_Color, Accent_Set);
               elsif Key = "source-metadata" then
                  Toggle (Result.Source_Metadata, Metadata_Set);
               elsif Key = "updated" then
                  Assign (Result.Updated, Updated_Set);
                  if not Valid_Date (To_String (Result.Updated)) then
                     Fail ("updated must be a valid date in YYYY-MM-DD form");
                  end if;
               elsif Key = "layout" then
                  Assign (Result.Layout, Layout_Set);
                  if Result.Layout /= "book" and Result.Layout /= "wiki" then
                     Fail ("layout must be book or wiki");
                  end if;
               elsif Key = "header-link-label" then
                  Assign (Result.Header_Label, Label_Set);
                  if Trim (To_String (Result.Header_Label)) = "" then
                     Fail ("empty header label");
                  end if;
               elsif Key = "header-link-url" then
                  Assign (Result.Header_URL, Link_Set);
                  if not Web_Links.Valid_URL (To_String (Result.Header_URL)) then
                     Fail ("invalid HTTPS header link");
                  end if;
               elsif Key = "footer" then
                  Assign (Result.Footer, Footer_Set);
               else
                  Fail ("unknown reader setting: " & Key);
               end if;
            elsif Section = "appearance" then
               if Key = "allow-accent" then
                  Toggle (Result.Can_Customize_Accent_Color, Accent_Set);
               elsif Key = "allow-palette" then
                  Toggle (Result.Allow_Palette, Allow_Palette_Set);
               elsif Key = "allow-font-size" then
                  Toggle (Result.Allow_Font_Size, Allow_Font_Size_Set);
               elsif Key = "allow-width" then
                  Toggle (Result.Allow_Width, Allow_Width_Set);
               else
                  Fail ("unknown appearance setting: " & Key);
               end if;
            elsif Section = "repository" then
               if Key = "url" then
                  Assign (Result.Repository, URL_Set);
                  if not Web_Links.Valid_URL (To_String (Result.Repository), GitHub => True) then
                     Fail ("expected https://github.com/owner/repository");
                  end if;
               elsif Key = "branch" then
                  Assign (Result.Branch, Branch_Set);
                  if not Web_Links.Valid_Path (To_String (Result.Branch))
                    or else Index (Result.Branch, " ") /= 0
                  then
                     Fail ("invalid branch");
                  end if;
               elsif Key = "prefix" then
                  Assign (Result.Prefix, Prefix_Set);
                  if not Web_Links.Valid_Path (To_String (Result.Prefix)) then
                     Fail ("invalid repository prefix");
                  end if;
               elsif Key = "revision" then
                  Assign (Result.Revision, Revision_Set);
                  if Length (Result.Revision) /= 40 or else
                    (for some C of To_String (Result.Revision) => C not in '0' .. '9' | 'a' .. 'f' | 'A' .. 'F')
                  then
                     Fail ("expected full commit revision");
                  end if;
               else
                  Fail ("unknown repository setting: " & Key);
               end if;
            elsif Section = "errors" then
               if Key = "not-found" then
                  Assign (Result.Not_Found, Not_Found_Set);
                  if Trim (To_String (Result.Not_Found)) = "" then
                     Fail ("empty not-found path");
                  end if;
               else
                  Fail ("unknown errors setting: " & Key);
               end if;
            elsif Section = "theme" then
               if Key /= "directory" then
                  Fail ("unknown theme setting: " & Key);
               end if;
               Assign (Result.Theme_Dir, Theme_Set);
            end if;
         end;
      end Parse;

      function Contains (Parent, Child : String) return Boolean is
        (Ada.Strings.Fixed.Index (Child & "/", Parent & "/") = 1);
   begin
      Validate ("book.toml");
      Open (File, In_File, "book.toml");
      while not End_Of_File (File) loop
         Number := Number + 1;
         Parse (Trim (Source_Line (File)));
      end loop;
      Close (File);
      if not Seen_Option (Base_URL) and then
        (Result.Head (Json_LD) = "on" or Result.Head (Open_Graph) = "on"
         or Result.Head (Sitemap) = "on" or Result.Head (Robots_Txt) = "on"
         or Result.Head (Generate) = "on" or To_String (Result.Head (X_Card)) in "summary" | "summary_large_image")
      then
         Fail ("public metadata requires base-url");
      end if;
      if Label_Set /= Link_Set then
         Fail ("header-link-label and header-link-url must be set together");
      end if;
      if (Branch_Set or Revision_Set or Prefix_Set) and not URL_Set then
         Fail ("missing repository url");
      end if;
      if Output_Override /= "" then
         Result.Output := To_Unbounded_String (Output_Override);
      end if;
      declare
         Src : constant String := To_String (Result.Source);
         Outdir : constant String := To_String (Result.Output);
      begin
         Validate (Src);
         if Not_Found_Set then
            Validate (Src & "/" & To_String (Result.Not_Found));
         end if;
         if Theme_Set then
            declare
               Dir : constant String := To_String (Result.Theme_Dir);
               function Overlaps (Path : String) return Boolean is
                 (Contains (Dir, Path) or else Contains (Path, Dir));
            begin
               Validate (Dir);
               if Overlaps (Src) or else Overlaps (Outdir)
                 or else Overlaps (Outdir & ".drama-tmp")
               then
                  raise Use_Error with "theme overlaps book paths: " & Dir;
               end if;
            end;
         end if;
         Validate (Outdir);
         if Contains (Src, Outdir) or else Contains (Outdir, Src) then
            raise Use_Error with "source and output directories overlap";
         end if;
      end;
      return Result;
   end Load;
end Settings;
