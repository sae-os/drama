package Includes is
   -- Expand directives in a chapter, keeping diagnostics on the directive line.
   procedure Read
     (Root, Chapter : String;
      Consume : access procedure (Text : String; Line : Positive));
end Includes;
