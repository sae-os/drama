with Books;
with Ada.Exceptions;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;

procedure Drama is
   Usage : constant String := "Usage: drama init | build | check | clean | --help | --version";
begin
   if Argument_Count /= 1 then
      Put_Line (Standard_Error, Usage);
      Set_Exit_Status (Failure);
   elsif Argument (1) = "init" then
      Books.Initialize;
   elsif Argument (1) = "build" then
      Books.Build;
   elsif Argument (1) = "check" then
      Books.Check;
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
