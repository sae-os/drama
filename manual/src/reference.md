# Commands and configuration

| Command | Effect |
| --- | --- |
| `drama init` | Create missing starter files |
| `drama build` | Render the book |
| `drama check` | Report broken local links without writing output |
| `drama test` | List marked examples |
| `drama serve` | Start the optional local preview |
| `drama clean` | Remove managed output |

## Book settings

The following `book.toml` uses the default directory names.

~~~toml
[book]
title = "Field Notes"
src = "src"

[build]
build-dir = "book"
~~~

Use disjoint relative paths. Keep generated output separate from personal
files. DRAMA tracks paths in `.drama-files`. Adding or removing paths can
block cleanup. Changes made directly to generated pages will be lost.

See [Publishing metadata](publishing.md) for tab titles, link previews and sitemap settings.
