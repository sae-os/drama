package Web_Links is
   function Valid_URL (URL : String; GitHub : Boolean := False) return Boolean;
   function Valid_Path (Path : String) return Boolean;
   function Encode (Path : String) return String;
end Web_Links;
