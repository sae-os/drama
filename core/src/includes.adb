with Source_Line;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;
with Chapters;
with GNAT.OS_Lib;
with Settings;

package body Includes is
   procedure Read
     (Root, Chapter : String;
      Consume : access procedure (Text : String; Line : Positive))
   is
      Prefix : constant String := "{{#include ";
      Input : File_Type;
      Number : Natural := 0;

      procedure Expand (Spec : String) is
         Colon : constant Natural := Index (Spec, ":");
         Stop : constant Natural := (if Colon = 0 then Spec'Last else Colon - 1);
         Name : constant String := Settings.Trim (Spec (Spec'First .. Stop));
         Path : constant String := Root & "/" & Chapters.Resolve (Chapter, Name);
         First : Positive := 1;
         Last : Positive := Positive'Last;
         File : File_Type;
         Current : Natural := 0;

         procedure Invalid is
         begin
            raise Data_Error with "invalid include range: " & Spec;
         end Invalid;

         function Bound (S : String) return Positive is
         begin
            if S = "" or else (for some C of S => C not in '0' .. '9') then
               Invalid;
            end if;
            return Positive'Value (S);
         exception
            when Constraint_Error =>
               raise Data_Error with "invalid include line: " & S;
         end Bound;
      begin
         if Colon /= 0 then
            declare
               Rest : constant String := Spec (Colon + 1 .. Spec'Last);
               Split : constant Natural := Index (Rest, ":");
            begin
               if Split = 0 then
                  First := Bound (Rest);
                  Last := First;
               else
                  if Split > Rest'First then
                     First := Bound (Rest (Rest'First .. Split - 1));
                  end if;
                  if Split < Rest'Last then
                     Last := Bound (Rest (Split + 1 .. Rest'Last));
                  end if;
                  if First > Last then
                     Invalid;
                  end if;
               end if;
            end;
         end if;
         Settings.Validate (Path);
         if not GNAT.OS_Lib.Is_Regular_File (Path) then
            raise Data_Error with "missing include: " & Path;
         end if;
         Open (File, In_File, Path);
         while Current < Last and then not End_Of_File (File) loop
            declare
               Text : constant String := Source_Line (File);
            begin
               Current := Current + 1;
               if Current >= First then
                  Consume (Text, Number);
               end if;
            end;
         end loop;
         Close (File);
         if Colon /= 0 and then (Current < First or (Last /= Positive'Last and Current < Last)) then
            Invalid;
         end if;
      end Expand;

      -- Recognize metadata before resolving includes. Replay the file when
      -- the opening rule is ordinary Markdown or the closing rule is missing.
      procedure Skip_Metadata is
         Has_Key : Boolean := False;
      begin
         if End_Of_File (Input) then
            return;
         end if;
         if Settings.Trim (Source_Line (Input)) = "---" then
            Number := 1;
            while not End_Of_File (Input) loop
               declare
                  Line : constant String := Settings.Trim (Source_Line (Input));
               begin
                  Number := Number + 1;
                  if Line in "---" | "..." then
                     exit when not Has_Key;
                     return;
                  elsif Line /= "" and then Line (1) /= '#' and then not Has_Key then
                     exit when Index (Line, ":") < 2;
                     Has_Key := True;
                  end if;
               end;
            end loop;
         end if;
         Reset (Input);
         Number := 0;
      end Skip_Metadata;
   begin
      Settings.Validate (Root & "/" & Chapter);
      Open (Input, In_File, Root & "/" & Chapter);
      Skip_Metadata;
      while not End_Of_File (Input) loop
         Number := Number + 1;
         declare
            Raw : constant String := Source_Line (Input);
            Line : constant String := Settings.Trim (Raw);
         begin
            if Index (Line, Prefix) = 1 and then Line (Line'Last - 1 .. Line'Last) = "}}" then
               Expand (Settings.Trim (Line (Prefix'Length + 1 .. Line'Last - 2)));
            else
               Consume (Raw, Number);
            end if;
         end;
      end loop;
      Close (Input);
   end Read;
end Includes;
