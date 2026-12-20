# Technical guides

Give readers a filename above a configuration example. They can search for
the filename and copy the code without the label.

## Configure the reader

~~~toml caption="book.toml"
[reader]
layout = "wiki"
section-numbering = "on"
source-metadata = "on"
updated = "2024-02-29"
~~~

Both switches default to "off". The first heading on each page starts at 1.
A jump from level one to level three produces 1.1. The outline uses the
same numbers. Link to the heading as usual. Changing the numbering keeps
existing fragment links and search results intact.

The optional date describes the edition of the whole book. Use a calendar
date in YYYY-MM-DD form. A configured [repository revision](navigation.md)
adds a link to the pinned source file. The first twelve characters appear
on the page and the full hash appears in the link title. Without either
field the source line disappears. A [custom template](themes.md) can
request this line directly.

## Label an example

Write a language name followed by one nonempty caption in double quotes.
Use backticks or tildes.

~~~md
```sh caption="Check the guide"
drama check
```
~~~

Either field can stand alone. Language names accept ASCII letters, digits
and the characters _ + - . #. Captions are literal text on one line.
They cannot contain double quotes. DRAMA never opens a file named by a
caption. Put explanatory prose above Mermaid diagrams and [shell tests](testing.md).
Their fence labels must remain exactly `mermaid` and `sh,test`.

## Mark a risk

Start a quote with an uppercase marker on its own line.

~~~md
> [!EXPERIMENTAL]
> The format may change.
~~~

> [!EXPERIMENTAL]
> The format may change.

> [!DANGER]
> Rebuilding replaces generated pages. Keep original work outside the output directory.

The other labels are NOTE, TIP, IMPORTANT, WARNING and CAUTION.

The reader displays familiar names such as Shell for sh and Bash for bash.
A listing keeps its label, caption and Copy button together while long
lines scroll underneath. The clipboard contains only the code.

Callout labels stay visible in print and without JavaScript. A triangle
marks a warning and an octagon marks danger. Explain the consequence
and how to avoid it in the first sentence. The icons come from
[Lucide](https://lucide.dev/license). The generated stylesheet includes
the Lucide and Feather notices so the icons work offline.
