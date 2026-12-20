with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package body Web_Links is
   function Valid_Path (Path : String) return Boolean is
      Full : constant String := "/" & Path & "/";
   begin
      return Index (Full, "//") = 0 and then Index (Full, "/./") = 0
        and then Index (Full, "/../") = 0
        and then (for all C of Path => C >= ' ' and C not in '\' | '#' | '?' | ASCII.DEL);
   end Valid_Path;

   function Valid_URL (URL : String; GitHub : Boolean := False) return Boolean is
      Scheme : constant String := "https://";
      First : constant Positive := URL'First + Scheme'Length;
      Slash : Natural;
   begin
      if URL'Length <= Scheme'Length or else Index (URL, Scheme) /= URL'First then
         return False;
      end if;
      Slash := Index (URL, "/", From => First);
      if Slash = 0 then
         Slash := URL'Last + 1;
      end if;
      declare
         Host : constant String := URL (First .. Slash - 1);
         Path : constant String := URL (Slash + 1 .. URL'Last);
      begin
         if Host = "" or else Host (First) = '.' or else Host (Host'Last) = '.'
           or else Index (Host, "..") /= 0
           or else (for some C of Host => C not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '.')
         then
            return False;
         end if;
         if GitHub then
            return Host = "github.com" and then Count (Path, "/") = 1
              and then Valid_Path (Path)
              and then (for all C of Path => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '.' | '_' | '/');
         end if;
         return Path = "" or else
           (Valid_Path (Path & (if Path (Path'Last) = '/' then "index" else ""))
            and then (for all C of Path => C not in ' ' | '%' | '<' | '>' | '"'));
      end;
   end Valid_URL;

   function Encode (Path : String) return String is
      Result : Unbounded_String;
      Hex : constant String := "0123456789ABCDEF";
   begin
      for C of Path loop
         if C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_' | '.' | '~' | '/' then
            Append (Result, C);
         else
            Append (Result, '%' & Hex (1 + Character'Pos (C) / 16) & Hex (1 + Character'Pos (C) mod 16));
         end if;
      end loop;
      return To_String (Result);
   end Encode;
end Web_Links;
