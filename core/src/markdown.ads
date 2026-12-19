package Markdown with SPARK_Mode is
   function Escape (C : Character) return String
     with Post => Escape'Result'Length in 1 .. 6;
   function Heading_Level (Line : String) return Natural
     with Post => Heading_Level'Result <= 6
       and then (Heading_Level'Result = 0
                 or else Heading_Level'Result < Line'Length);
end Markdown;
