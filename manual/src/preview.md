# Local preview

Build the preview package from the DRAMA repository root and put its
executable first on your search path.

~~~sh
nix build .#preview
export PATH="$PWD/result/bin:$PATH"
cd field-notes
drama serve
~~~

Open [the local reader](http://127.0.0.1:8000/). Use `drama serve --port 0`
to let the operating system pick an available port.

## Edit a chapter

The server watches the source and theme directories and `book.toml`. It groups rapid
saves into one build. Connected browsers reload after a successful build.
If a chapter is missing, restore it or fix its summary entry and save again.

Only the preview injects the WebSocket client. Publish the contents of
the configured output directory to serve a static site.
