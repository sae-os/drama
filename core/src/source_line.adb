with Ada.Strings.Fixed;

function Source_Line (File : Ada.Text_IO.File_Type) return String is
   use Ada.Text_IO;
   Number : constant Positive_Count := Line (File);
   S : constant String := Get_Line (File);
   Remaining : Natural := 0;
   Low : Natural := 16#80#;
   High : Natural := 16#BF#;
   B : Natural;

   procedure Invalid with No_Return is
   begin
      raise Data_Error with Name (File) & ":" &
        Ada.Strings.Fixed.Trim (Number'Image, Ada.Strings.Left) & ": invalid UTF-8";
   end Invalid;
begin
   for C of S loop
      B := Character'Pos (C);
      if Remaining > 0 then
         if B not in Low .. High then
            Invalid;
         end if;
         Remaining := Remaining - 1;
         Low := 16#80#;
         High := 16#BF#;
      elsif B >= 16#80# then
         --  Exclude overlong sequences, surrogate code points and values
         --  above U+10FFFF by narrowing the first continuation byte.
         Low := (case B is when 16#E0# => 16#A0#, when 16#F0# => 16#90#, when others => 16#80#);
         High := (case B is when 16#ED# => 16#9F#, when 16#F4# => 16#8F#, when others => 16#BF#);
         case B is
            when 16#C2# .. 16#DF# => Remaining := 1;
            when 16#E0# .. 16#EF# => Remaining := 2;
            when 16#F0# .. 16#F4# => Remaining := 3;
            when others => Invalid;
         end case;
      end if;
   end loop;
   if Remaining /= 0 then
      Invalid;
   end if;
   return S;
end Source_Line;
