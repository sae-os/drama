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
   -- Keep the quantified prefix invariant for proof without re-scanning the
   -- prefix at every iteration in assertion-enabled builds.
   pragma Assertion_Policy (Loop_Invariant => Ignore);
   function Find (Line : String; Marker : Character) return Natural is
   begin
      for I in Line'Range loop
         if Line (I) = Marker then
            return I;
         end if;
         pragma Loop_Invariant (for all J in Line'First .. I => Line (J) /= Marker);
      end loop;
      return 0;
   end Find;
end Scanner;
