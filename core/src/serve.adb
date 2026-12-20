with System;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Books;
with GNAT.OS_Lib;

with Interfaces.C.Strings;
with Settings;

procedure Serve (Port : Natural) is
   use type GNAT.OS_Lib.String_Access;
   use Interfaces.C;
   use Interfaces.C.Strings;
   Config : constant Settings.Config := Settings.Load;
   Path : GNAT.OS_Lib.String_Access :=
     GNAT.OS_Lib.Locate_Exec_On_Path (Ada.Command_Line.Command_Name);
   function Exec (File : chars_ptr; Args : System.Address) return int
     with Import, Convention => C, External_Name => "execv";
begin
   if Path = null then
      raise Ada.Text_IO.Use_Error with "cannot locate drama";
   end if;
   declare
      Helper : constant String := Ada.Directories.Containing_Directory (Path.all)
        & "/drama-preview";
   begin
      if not GNAT.OS_Lib.Is_Executable_File (Helper) then
         raise Ada.Text_IO.Use_Error with "preview helper missing, run make preview";
      end if;
      Books.Build;
      -- Replace the CLI so interrupts reach the preview process directly.
      declare
         Args : aliased chars_ptr_array :=
           (New_String (Helper), New_String (To_String (Config.Output)),
            New_String (Settings.Trim (Port'Image)), New_String (Path.all),
            New_String (To_String (Config.Source)),
            New_String (To_String (Config.Theme_Dir)), Null_Ptr);
         Status : int;
      begin
         GNAT.OS_Lib.Free (Path);
         Status := Exec (Args (0), Args'Address);
         if Status = -1 then
            raise Ada.Text_IO.Use_Error with "cannot start preview";
         end if;
      end;
   end;
end Serve;
