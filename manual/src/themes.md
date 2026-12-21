# Local themes

Start with a book created by `drama init`. Create a directory named
`skin` next to `book.toml` and append this section to the configuration.

~~~toml
[theme]
directory = "skin"
~~~

Create `skin/theme.css` and run `drama check` followed by `drama build`.

~~~css
:root { --accent: #95400d; }
@media (prefers-color-scheme: dark) {
  :root { --accent: #ffb475; }
}
~~~

The reader loads your stylesheet after its own. Other color variables
include `--paper`, `--ink`, `--line`, `--wash`, `--warm` and `--muted`.
Remove the configuration section to restore the embedded theme.
For a full example, copy the repository's `docs/field-theme` directory
to `skin` before adding the section.

## Files

Use a dedicated directory separate from source, output and staging.
Absolute paths, symlinks, backslashes and dot components are rejected.
A configured directory must exist. All files inside are optional.

| Entry | Purpose |
| --- | --- |
| theme.css | Local style overrides |
| theme.js | Deferred browser script following the reader |
| logo.svg | Decorative logo beside the book title |
| favicon.svg | Browser icon |
| assets/ | Public files copied recursively, including hidden files |
| page.html | Page template used at build time |

Published files live under `_drama/theme/`. Reserve that path in the
source tree. Reference assets from CSS with `url("assets/banner.svg")`.
DRAMA adjusts its generated links for nested chapters. Literal links
in custom HTML stay as written. The builder checks paths and slots.
It does not parse CSS or verify URLs inside scripts or templates.

## Page template

See [reader navigation](navigation.md) for the optional breadcrumbs and tools slots.

~~~html
<!doctype html>
<html{{language}}><head><meta charset="utf-8">
<title>{{title}}</title>{{head-metadata}}{{assets}}</head>
<body>{{header}}
<div class="layout">{{navigation}}{{article}}</div>
{{outline}}{{footer}}</body></html>
~~~

Use each required slot exactly once on a single line. Place `{{title}}`
inside the title element and `{{assets}}` in the head. Put `{{header}}`,
`{{navigation}}` and `{{article}}` in the body. These include the skip link,
search controls, chapter links and main element. Optional `{{outline}}`
lists heading links. Place `{{metadata}}` after `{{article}}` to show the edition
and pinned revision even when the built-in source line is off. The separate
`{{footer}}` slot prints the configured footer or book title. Unknown,
duplicate or unfinished slots stop the build.

Only use trusted themes. DRAMA escapes book text and inserts rendered
fragments once. It copies literal template markup verbatim. Keep slots
out of attributes and scripts. Theme scripts run in readers' browsers.
Keep dependencies local for offline use. Preview watches the selected
directory and keeps the last successful output after a failed rebuild.

## Appearance controls

Include `{{appearance}}` once in the body to enable [reader preferences](appearance.md).
Place it outside other forms. Omitting the slot keeps the template in control.

Set `--paper` and `--wash` on the root for opaque page and panel backgrounds.
Use `--ink`, `--muted`, `--line`, `--warm` and `--accent` for text, secondary
text, borders, highlights and links. Use light-dark() to follow the active
color scheme. Test your own defaults for contrast in every palette. A reader
accent takes precedence on screen when the backgrounds resolve to opaque RGB.

~~~css
:root { --accent: light-dark(#95400d, #ffb475) }
~~~

## Wiki titles and reader controls

In wiki layouts, the title slot combines the chapter label and book title.
The custom error page uses 404 and the book title. Serve the site at the
origin root so error page links work even when the requested URL is nested.

Use an appearance table to control what readers can change.

~~~toml
[appearance]
allow-accent = "off"
allow-palette = "on"
allow-font-size = "on"
allow-width = "on"
~~~

Locked settings ignore saved choices. Reset all clears only the choices
the reader can currently change. Lock all four to hide the panel.
