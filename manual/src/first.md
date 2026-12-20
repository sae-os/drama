# Your first book

DRAMA turns Markdown chapters into a static site. To try it from a source
checkout, run these commands in the repository root with Nix flakes enabled.

~~~sh
nix build .#core
export PATH="$PWD/result/bin:$PATH"
mkdir field-notes
cd field-notes
drama init
drama check
drama build
~~~

Open `book/index.html` directly in a browser. Edit `src/introduction.md`
and run `drama build` again. Repeating `drama init` keeps existing files.

## Reading offline

Press `/` to [search the book](search.md), Enter to open the first match and Escape to
clear the search. The left and right arrow keys change chapters. Without
JavaScript you can follow the chapter links and read every page.

For automatic rebuilds, set up [local preview](preview.md).
