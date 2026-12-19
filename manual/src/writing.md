# Chapters and includes

Add a file under `src/` and list it in `src/SUMMARY.md`. The first published
chapter is also the home page. Indent child chapters under their parent.

~~~markdown
# Summary
- [Introduction](introduction.md)
  - [Setup](guide/setup.md)
- [Future chapter]()
~~~

Empty targets are drafts. Link to a heading with a relative Markdown path
such as `[Setup](guide/setup.md#install)`. Run `drama check` to find broken
chapter links, anchors and asset paths.

## Include a file

Place `{{#include examples/hello.adb:2:5}}` alone on a line inside a code
fence to show lines two through five. Omit the range for the full file.
Paths start beside the chapter and must stay inside the source directory.

> Non-Markdown assets are copied in full. Keep private files outside the source tree.

See [testing examples](testing.md) to opt into running shell snippets.
