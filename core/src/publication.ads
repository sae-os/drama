package Publication is
   -- Empty staging validates the same input set without writing files.
   procedure Theme_Files (Root, Source : String; Staging : String := "");
   procedure Publish (Source, Staging, Output : String);
   procedure Clean (Output : String);
end Publication;
