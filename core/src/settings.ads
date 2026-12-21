with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Settings is
   type Field is (Base_URL, Description, Author, Author_Type, Language, Title_Template,
                   Theme_Color, Robots, Json_LD, Open_Graph, X_Card, Image,
                   Image_Alt, Locale, Sitemap, Robots_Txt, Generate,
                   Background, Foreground, Accent, Logo, Watermark, Watermark_Opacity);
   type Options is array (Field) of Unbounded_String;
   type Config is record
      Head : Options;
      Theme_Dir : Unbounded_String;
      Layout : Unbounded_String := To_Unbounded_String ("book");
      Fuzzy, Suggestions : Boolean := True;
      Max_Results : Positive range 1 .. 100 := 10;
      Section_Numbering : Boolean := False;
      Palette : Unbounded_String := To_Unbounded_String ("system");
      Can_Customize_Accent_Color : Boolean := False;
      Allow_Palette : Boolean := True;
      Allow_Font_Size : Boolean := True;
      Allow_Width : Boolean := True;
      Source_Metadata : Boolean := False;
      Updated : Unbounded_String;
      Header_Label, Header_URL, Footer : Unbounded_String;
      Repository, Branch, Revision, Prefix : Unbounded_String;
      Not_Found : Unbounded_String;
      Title  : Unbounded_String := To_Unbounded_String ("My Book");
      Source : Unbounded_String := To_Unbounded_String ("src");
      Output : Unbounded_String := To_Unbounded_String ("book");
   end record;

   function Load (Output_Override : String := "") return Config;
   --  Reject unsafe components before using a relative filesystem path.
   procedure Validate (Path : String);
   function Valid_Date (S : String) return Boolean;
   function Trim (S : String) return String;
end Settings;
