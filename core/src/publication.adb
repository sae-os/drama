with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories; use Ada.Directories;
with Ada.Text_IO; use Ada.Text_IO;
with Settings;

package body Publication is
   package Names is new Ada.Containers.Indefinite_Ordered_Sets (String);
   Marker : constant String := ".drama-files";

   --  Record directories too, so even an unrelated empty directory blocks clean.
   function Inventory (Root : String) return Names.Set is
      Files : Names.Set;

      procedure Visit (Prefix : String) is
         procedure Inspect (Node : Directory_Entry_Type) is
            Name : constant String := Simple_Name (Node);
            Path : constant String := Prefix & Name;
         begin
            if Name in "." | ".." then
               return;
            end if;
            Settings.Validate (Root & "/" & Path);
            case Kind (Node) is
               when Directory =>
                  Files.Insert (Path & "/");
                  Visit (Path & "/");
               when Ordinary_File =>
                  Files.Insert (Path);
               when Special_File =>
                  raise Ada.Text_IO.Use_Error with "special file: " & Path;
            end case;
         end Inspect;
      begin
         Search (Root & "/" & Prefix, "*", Process => Inspect'Access);
      end Visit;
   begin
      Settings.Validate (Root);
      Visit ("");
      return Files;
   end Inventory;

   procedure Theme_Files (Root, Source : String; Staging : String := "") is
      Prefix : constant String := "_drama/theme";
   begin
      if Root = "" then
         return;
      elsif not Exists (Root) or else Kind (Root) /= Directory then
         raise Ada.Text_IO.Use_Error with "missing theme directory: " & Root;
      elsif Exists (Source & "/" & Prefix) then
         raise Ada.Text_IO.Use_Error with "reserved theme path: " & Source & "/" & Prefix;
      end if;
      for Path of Inventory (Root) loop
         -- Only publish designated assets, never the template or project files.
         if Path in "theme.css" | "theme.js" | "logo.svg" | "favicon.svg"
           or else (Path'Length > 7 and then Path (1 .. 7) = "assets/")
         then
            if Staging /= "" and then Path (Path'Last) /= '/' then
               declare
                  Target : constant String := Staging & "/" & Prefix & "/" & Path;
               begin
                  Create_Path (Containing_Directory (Target));
                  Copy_File (Root & "/" & Path, Target);
               end;
            end if;
         elsif Path in "theme.css/" | "theme.js/" | "logo.svg/" | "favicon.svg/"
           | "page.html/" | "assets"
         then
            raise Ada.Text_IO.Use_Error with "wrong theme entry type: " & Root & "/" & Path;
         end if;
      end loop;
   end Theme_Files;

   procedure Clean (Output : String) is
      File : File_Type;
      use type Names.Set;
      Expected : Names.Set;
   begin
      Settings.Validate (Output);
      if not Exists (Output) then
         return;
      end if;
      declare
         Actual : constant Names.Set := Inventory (Output);
      begin
         if not Actual.Is_Empty then
            if not Actual.Contains (Marker) then
               raise Ada.Text_IO.Use_Error with "unmanaged output directory: " & Output;
            end if;
            Open (File, In_File, Output & "/" & Marker);
            Expected.Insert (Marker);
            while not End_Of_File (File) loop
               Expected.Include (Get_Line (File));
            end loop;
            Close (File);
            if Expected /= Actual then
               raise Ada.Text_IO.Use_Error with "output file list changed: " & Output;
            end if;
         end if;
         -- Only remove paths found during inspection, never follow a new subtree.
         for Path of reverse Actual loop
            Settings.Validate (Output & "/" &
              (if Path (Path'Last) = '/' then Path (Path'First .. Path'Last - 1) else Path));
            if Path (Path'Last) = '/' then
               Delete_Directory (Output & "/" & Path);
            else
               Delete_File (Output & "/" & Path);
            end if;
         end loop;
      end;
      Delete_Directory (Output);
   end Clean;

   procedure Publish (Source, Staging, Output : String) is
      File : File_Type;
   begin
      for Path of Inventory (Source) loop
         if Path = Marker then
            raise Ada.Text_IO.Use_Error with "reserved asset: " & Path;
         elsif Path (Path'Last) /= '/' and then Extension (Path) /= "md" then
            declare
               Target : constant String := Staging & "/" & Path;
            begin
               if Exists (Target) then
                  raise Ada.Text_IO.Use_Error with "asset conflicts with page: " & Path;
               end if;
               Create_Path (Containing_Directory (Target));
               Copy_File (Source & "/" & Path, Target);
            end;
         end if;
      end loop;
      declare
         Files : constant Names.Set := Inventory (Staging);
      begin
         Create (File, Out_File, Staging & "/" & Marker);
         for Path of Files loop
            Put_Line (File, Path);
         end loop;
         Close (File);
      end;
      Clean (Output);
      Rename (Staging, Output);
   end Publish;
end Publication;
