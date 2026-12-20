# Reader navigation

DRAMA uses the order and indentation in `src/SUMMARY.md`. A chapter can
belong to a section even when its Markdown file lives elsewhere.
Previous and next links skip drafts.

## Choose a layout

The default `book` layout places chapters beside the text. To add
breadcrumbs, a page outline and collapsible sidebars, append this to
`book.toml` and rebuild.

~~~toml
[reader]
layout = "wiki"
header-link-label = "Project"
header-link-url = "https://example.org/"
footer = "Field guide contributors"
~~~

The header link and plain text footer are optional in either layout.
Supply both link fields together. Use a direct HTTPS address with a DNS
hostname and a simple path, without credentials, query or fragment.

## Link a category to an overview

In `SUMMARY.md`, a part heading can point to a published chapter or one
of its headings. For example, if `home.md` contains `## Development`:

~~~markdown
# Summary
- [Home](home.md)
# [Development](home.md#development)
- [Setup](guides/setup.md)
  - [Debugging](guides/debugging.md)
~~~

On Debugging, the trail links the book title to the homepage, Development
to its overview, and Setup to the parent chapter. The current page stays
plain text. The links work without JavaScript, including from nested pages.

Paths are relative to the summary. The target must appear as a published
chapter somewhere in the summary. A category link adds no chapter to the
reading order. Both `drama check` and `drama build` reject missing targets
and anchors. Plain headings such as `# Development` and draft ancestors
remain text.

## Page outline

The outline follows heading levels and uses the same
anchors as the article. A skipped level attaches to the nearest higher
heading. No extra heading is needed.

On smaller screens the page controls move above the article. Use the
disclosure triangles to hide or show navigation. With JavaScript, the page
panel starts closed at 72rem or below and the chapter list at 46rem or
below. Without it both start open and still work. Fragment links and the
Back button work offline. With scripts enabled the outline marks the
active section as you read.

## Link a GitHub repository

~~~toml
[repository]
url = "https://github.com/example/field-guide"
branch = "docs/main"
prefix = "manual"
~~~

Use the repository URL without a trailing slash or clone suffix. The URL
alone enables issue reporting. A branch enables editing, history and source
links. Omit the prefix when the book lives at the repository root.
For this example a chapter in `src/guide/README.md` links to
`manual/src/guide/README.md`, even when it also serves as the homepage.

To pin source links, set `revision` in the same section to a full
40-digit hexadecimal Git commit ID. The permanent link and source view
use that commit. Editing and history still use the configured branch.
DRAMA builds these URLs offline. Verify that the branch and revision exist
before publishing your book.

## Custom layouts

A [custom page template](themes.md) controls placement even with
`layout = "wiki"`. It can include `{{breadcrumbs}}`, `{{outline}}`
and `{{tools}}` once each. The footer slot uses the book title when
footer text is absent. No repository configuration means no tools markup.
Use the classes `.chapters`, `.breadcrumbs`, `.outline`, `.tools`
and `.home` to style the generated controls.
