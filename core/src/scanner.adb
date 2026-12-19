package body Scanner with SPARK_Mode is
   function Run (Line : String; Offset : Natural; Marker : Character)
     return Natural
   is
      Cursor : Natural := Offset;
   begin
      while Cursor < Line'Length and then Line (Line'First + Cursor) = Marker loop
         pragma Loop_Invariant (Cursor in Offset .. Line'Length - 1);
         pragma Loop_Variant (Increases => Cursor);
         Cursor := Cursor + 1;
      end loop;
      return Cursor;
   end Run;
end Scanner;
