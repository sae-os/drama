with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.OS_Lib; use GNAT.OS_Lib;

package body Cards is
   use Settings;
   function Mark (Config : Settings.Config) return String is
     (if Config.Head (Logo) = "" then "-"
      else To_String (Config.Theme_Dir) & "/" & To_String (Config.Head (Logo)));

   procedure Check (Config : Settings.Config) is
      Path : constant String := Mark (Config);
   begin
      if Path /= "-" then
         Validate (Path);
         if not Is_Regular_File (Path) or else Ada.Directories.Extension (Path) not in "png" | "svg" then
            raise Ada.Text_IO.Data_Error with "expected a local theme PNG or SVG logo";
         end if;
      end if;
   end Check;

   procedure Draw (Config : Settings.Config; Path, Title, Description : String) is
      Target : constant String := To_String (Config.Output) & "/" & Path;
      function Option (F : Settings.Field; Default : String) return String is
        (if Config.Head (F) = "" then Default else To_String (Config.Head (F)));
      Helper : GNAT.OS_Lib.String_Access;
      Success : Boolean;
   begin
      -- The index alias and the first chapter share one card.
      if Ada.Directories.Exists (Target) then
         return;
      end if;
      Ada.Directories.Create_Path (Ada.Directories.Containing_Directory (Target));
      Helper := Locate_Exec_On_Path ("drama-card");
      if Helper = null then
         raise Ada.Text_IO.Use_Error with "missing drama-card on PATH, install the cards package";
      end if;
      declare
         Args : Argument_List :=
           (new String'(Target), new String'(To_String (Config.Title)), new String'(Title),
            new String'(Description), new String'(Option (Background, "#161616")),
            new String'(Option (Foreground, "#eeeeee")), new String'(Option (Accent, "#ff873d")),
            new String'(Mark (Config)), new String'(Option (Watermark, "original")),
            new String'(Option (Watermark_Opacity, "15")));
      begin
         Spawn (Helper.all, Args, Success);
         for Arg of Args loop
            Free (Arg);
         end loop;
         Free (Helper);
      end;
      if not Success or else not Is_Regular_File (Target) then
         raise Ada.Text_IO.Use_Error with "failed to generate " & Path;
      end if;
   end Draw;
end Cards;
