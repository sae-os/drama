with Interfaces.C;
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

   procedure Inspect_Output (Output : String; Remove : Boolean) is
      use Interfaces.C;
      function Access_Mode (Path : char_array; Mode : int) return int
        with Import, Convention => C, External_Name => "access";

      procedure Require_Writable (Directory : String) is
      begin
         --  Deleting entries requires write and search access on their parent.
         if Access_Mode (To_C (Directory), 3) /= 0 then
            raise Ada.Text_IO.Use_Error with "cannot clean directory: " & Directory;
         end if;
      end Require_Writable;

      File : File_Type;
      use type Names.Set;
      Expected : Names.Set;
   begin
      Settings.Validate (Output);
      if not Ada.Directories.Exists (Output) then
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
         Require_Writable (Output);
         for Path of Actual loop
            if Path (Path'Last) = '/' then
               Require_Writable (Output & "/" & Path);
            end if;
         end loop;
         if not Remove then
            return;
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
   end Inspect_Output;

   procedure Clean (Output : String) is
   begin
      Inspect_Output (Output, Remove => True);
   end Clean;

   --  Linux renameat2 publishes a complete sibling without a gap. Never
   --  replace a destination that appeared after the initial inspection.
   procedure Install (Staging, Output : String) is
      use Interfaces.C;
      function Rename_At (From_Dir : int; From_Path : char_array;
                          To_Dir : int; To_Path : char_array; Flags : unsigned) return int
        with Import, Convention => C, External_Name => "renameat2";
      Current_Dir : constant int := -100;
      No_Replace : constant unsigned := 1;
      Exchange : constant unsigned := 2;
      Existing : constant Boolean := Ada.Directories.Exists (Output);
   begin
      Inspect_Output (Output, Remove => False);
      if Rename_At (Current_Dir, To_C (Staging), Current_Dir, To_C (Output),
                    (if Existing then Exchange else No_Replace)) /= 0 then
         raise Ada.Text_IO.Use_Error with "cannot atomically publish: " & Output;
      end if;
      if Existing then
         --  The previous site now occupies Staging. Revalidate ownership
         --  before cleanup and preserve unexpected entries for inspection.
         begin
            Clean (Staging);
         exception
            when others =>
               Put_Line (Standard_Error, "drama: inspect previous output: " & Staging);
         end;
      end if;
   end Install;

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
      Install (Staging, Output);
   end Publish;
end Publication;
