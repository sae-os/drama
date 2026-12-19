with Ada.Containers.Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with Blocks;
with Chapters;
with GNAT.OS_Lib;
with Settings;

package body Examples is
   type Example is record
      Location, Script : Unbounded_String;
   end record;
   package Cases is new Ada.Containers.Vectors (Positive, Example);

   procedure Run (Item : Example; Shell : String) is
      use GNAT.OS_Lib;
      Args : Argument_List :=
        (new String'("-eu"), new String'("-c"), new String'(To_String (Item.Script)));
      Status : Integer;
   begin
      Put_Line ("Running " & To_String (Item.Location));
      Flush;
      Status := Spawn (Shell, Args);
      for Arg of Args loop
         Free (Arg);
      end loop;
      if Status /= 0 then
         raise Data_Error with To_String (Item.Location) & ": example failed (exit"
           & Status'Image & ")";
      end if;
   end Run;

   procedure Test (Execute : Boolean) is
      use type Chapters.Kind;
      use type GNAT.OS_Lib.String_Access;
      Root : constant String := To_String (Settings.Load.Source);
      Contents : constant Chapters.Lists.Vector := Chapters.Read (Root);
      Items : Cases.Vector;
      Shell : GNAT.OS_Lib.String_Access;

      procedure Collect (Chapter : String; Line : Positive; Script : String) is
         Location : constant String := Root & "/" & Chapter & ":" & Settings.Trim (Line'Image);
      begin
         if (for some C of Script => C = ASCII.NUL) then
            raise Data_Error with Location & ": NUL in example";
         end if;
         Items.Append (Example'(To_Unbounded_String (Location), To_Unbounded_String (Script)));
      end Collect;
   begin
      -- Parse every chapter before starting even the first shell.
      for Node of Contents loop
         if Node.Form = Chapters.Chapter then
            declare
               Parsed : constant Blocks.Tokens.Vector :=
                 Blocks.Read (Root, To_String (Node.Source), Collect'Access);
               pragma Unreferenced (Parsed);
            begin
               null;
            end;
         end if;
      end loop;
      if Items.Is_Empty then
         Put_Line ("No sh,test examples found.");
      elsif not Execute then
         for Item of Items loop
            Put_Line (To_String (Item.Location) & " sh,test");
         end loop;
         Put_Line ("Listed only. Use drama test --run for trusted books.");
      else
         Shell := GNAT.OS_Lib.Locate_Exec_On_Path ("sh");
         if Shell = null then
            raise Use_Error with "sh is required to run examples";
         end if;
         for Item of Items loop
            Run (Item, Shell.all);
         end loop;
         GNAT.OS_Lib.Free (Shell);
         Put_Line ("Passed " & Settings.Trim (Items.Length'Image) & " examples.");
      end if;
   end Test;
end Examples;
