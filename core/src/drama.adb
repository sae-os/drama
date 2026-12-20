with Examples;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Settings;
with Serve;
with Books;
with Ada.Exceptions;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;

procedure Drama is
   Usage : constant String := "Usage: drama init | build [--output DIR] | check | test [--run] | serve [--port N] | clean | --help | --version";
begin
   if Argument_Count = 2 and then Argument (1) = "test" and then Argument (2) = "--run" then
      Examples.Test (Execute => True);
   elsif Argument_Count = 3 and then Argument (1) = "build" and then Argument (2) = "--output" then
      if Argument (3) = "" then
         raise Data_Error with "empty output directory";
      end if;
      Books.Build (Argument (3));
   elsif Argument_Count = 3 and then Argument (1) = "serve" and then Argument (2) = "--port" then
      declare
         subtype Port_Number is Natural range 0 .. 65_535;
         Port : Port_Number;
      begin
         begin
            Port := Port_Number'Value (Argument (3));
         exception
            when Constraint_Error => raise Data_Error with "invalid port";
         end;
         Serve (Port);
      end;
   elsif Argument_Count /= 1 then
      Put_Line (Standard_Error, Usage);
      Set_Exit_Status (Failure);
   elsif Argument (1) = "test" then
      Examples.Test (Execute => False);
   elsif Argument (1) = "init" then
      Books.Initialize;
   elsif Argument (1) = "build" then
      if Ada.Environment_Variables.Exists ("DRAMA_PREVIEW_PATHS") then
         declare
            Config : constant Settings.Config := Settings.Load;
         begin
            Put_Line (To_String (Config.Source));
            Put_Line (To_String (Config.Output));
            Put_Line (To_String (Config.Theme_Dir));
            Flush;
         end;
      end if;
      Books.Build;
   elsif Argument (1) = "check" then
      Books.Check;
   elsif Argument (1) = "serve" then
      Serve (8000);
   elsif Argument (1) = "clean" then
      Books.Clean;
   elsif Argument (1) in "--help" | "-h" then
      Put_Line (Usage);
   elsif Argument (1) in "--version" | "-V" then
      Put_Line ("drama 0.1.0");
   else
      Put_Line (Standard_Error, "Unknown command: " & Argument (1));
      Put_Line (Standard_Error, Usage);
      Set_Exit_Status (Failure);
   end if;
exception
   when Error : others =>
      Put_Line (Standard_Error, "drama: " & Ada.Exceptions.Exception_Message (Error));
      Set_Exit_Status (Failure);
end Drama;
