package body Markdown with SPARK_Mode is
   function Escape (C : Character) return String is
     (case C is
         when '&' => "&amp;",
         when '<' => "&lt;",
         when '>' => "&gt;",
         when '"' => "&quot;",
         when ''' => "&#39;",
         when others => (1 => C));

   function Heading_Level (Line : String) return Natural is
      Level : Natural := 0;
   begin
      for I in Line'Range loop
         pragma Loop_Invariant (Level = I - Line'First and Level <= 6);
         if Line (I) = ' ' then
            return Level;
         elsif Line (I) /= '#' or else Level = 6 then
            return 0;
         end if;
         Level := Level + 1;
      end loop;
      return 0;
   end Heading_Level;
end Markdown;
