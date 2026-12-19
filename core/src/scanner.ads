package Scanner with SPARK_Mode is
   --  Offset counts consumed bytes. A nonempty run always advances it.
   function Run (Line : String; Offset : Natural; Marker : Character)
     return Natural
     with Pre => Offset <= Line'Length,
          Post => Run'Result in Offset .. Line'Length
            and then (if Offset < Line'Length and then Line (Line'First + Offset) = Marker
                      then Run'Result > Offset);
end Scanner;
