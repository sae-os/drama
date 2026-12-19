package Scanner with SPARK_Mode is
   --  Offset counts consumed bytes. A nonempty run always advances it.
   function Run (Line : String; Offset : Natural; Marker : Character)
     return Natural
     with Pre => Offset <= Line'Length,
          Post => Run'Result in Offset .. Line'Length
            and then (if Offset < Line'Length and then Line (Line'First + Offset) = Marker
                      then Run'Result > Offset);
   --  Return a one-based string index, or zero when the delimiter is absent.
   function Find (Line : String; Marker : Character) return Natural
     with Post =>
       (if Find'Result = 0 then (for all C of Line => C /= Marker)
        else Find'Result in Line'Range and then Line (Find'Result) = Marker
          and then (for all I in Line'First .. Find'Result - 1 => Line (I) /= Marker));
end Scanner;
