# Reader preferences

Open **Appearance** in the book header or expand **On this page** in the
wiki sidebar. Use Tab to reach each group and arrow keys to change a choice.
Select small, standard or large text. Wide reading width uses the space
available beside chapter navigation. On a phone the two widths can look alike.

## Color and contrast

System follows your device. Light, Dark and Black override it. Pick an accent
for links and highlighted text. The displayed hexadecimal value is your choice.
If it falls below 4.5 to 1 contrast against either the page or the panel,
DRAMA keeps the theme accent and explains why. Switching palettes checks
your choice again. **Reset accent** clears only that choice.

## Where settings live

DRAMA saves choices in browser storage under the book's generated asset root.
The index, chapter aliases and nested chapters share them. **Reset all**
removes this book's record and restores the author's defaults. If storage
is blocked, changes last for the current page. Browsers vary in how they
share storage for local files. Use [local preview](preview.md) to read
across chapters under one origin.

## Author defaults

To start a wiki with a dark background, add these keys to the reader
section of book.toml.

~~~toml caption="book.toml"
[reader]
layout = "wiki"
palette = "dark"
~~~

Choose one of `system`, `light`, `dark` or `black`. Omitting the setting
selects system. Without scripts the configured palette still applies and
the controls stay hidden. Print uses light colors and standard sizing.
