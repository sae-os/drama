with Ada.Text_IO;

--  Read a line of author text without transcoding its UTF-8 bytes.
function Source_Line (File : Ada.Text_IO.File_Type) return String;
