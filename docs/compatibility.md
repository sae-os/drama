# Book compatibility

The Nix lock pins mdBook 0.5.4 as a test reference. DRAMA runs independently.
The configuration reader accepts a subset of TOML, with one setting per line.

| Setting | Default | Behaviour |
| --- | --- | --- |
| `[book] title` | My Book | Escaped in the HTML title |
| `[book] src` | src | Relative chapter directory |
| `[build] build-dir` | book | Relative output directory |
| `[reader] layout` | book | Use `wiki` for collapsible navigation |
| `[reader]` link and footer settings | Absent | Optional header link and footer text |
| `[repository]` | Absent | Optional GitHub actions for Markdown sources |
| `[theme] directory` | Absent | Local theme overrides |
| Other keys | Ignored outside reader, repository and theme sections | Single-line assignments only |

Use single or double quoted strings without escapes. Invalid supported values
and duplicate keys report the configuration line. Directory paths must be
disjoint and relative, without symlinks, empty components, dot or parent steps.

## Chapters

List chapters in `SUMMARY.md` using `- [Title](path.md)`. Indent children
consistently. Use `# Part name` for parts and `[Draft]()` for unpublished
entries. The first published page also appears at `index.html`. A directory's
`README.md` becomes its index. Missing chapters, output collisions and paths
outside the source tree stop the build. Simple inline links to listed Markdown
chapters resolve relative to the linking chapter.

## Output and cleanup

Each page has nested chapter navigation and previous/next links that skip
drafts. Non-Markdown files under the source directory are copied verbatim,
including hidden files. Keep private files out of that directory.

The builder renders into a fresh sibling directory before replacing output.
It rejects asset collisions and symbolic links. Both rebuild and `drama clean`
check the output against `.drama-files`. Added or missing paths stop cleanup.
The list tracks paths, so editing a generated file in place does not protect
its contents. An empty directory may be removed. A missing directory is fine.

## Block parsing and proofs

DRAMA accepts space-indented lists, explicit quote markers and backtick or
tilde fences. Lists and quotes each have a 64-level limit. An open fence
extends through the last line. Code contents stay literal and HTML-escaped.

GNATprove with Z3 discharged all checks in Markdown (escaping and heading
bounds) and Scanner (run bounds, termination and progress on a match).
Scanner assumes the starting offset is within the string length. The Ada
block parser, filesystem, renderer and callers are covered by tests outside
these proofs. Run `make prove` for the per-package report.

## Inline content

The reader accepts single-line emphasis, strong text, code spans, links,
images and pipe tables. HTML outside the allowlist below is escaped. Attribute values escape
both quote characters. Links support local paths, fragments, HTTP, HTTPS
and mailto. Unsupported schemes and absolute paths render as plain labels.

Heading IDs lowercase ASCII letters, preserve non-ASCII bytes, turn spaces
into hyphens and drop ASCII punctuation except hyphens and underscores.
Repeated IDs gain numeric suffixes starting at `-1`. The slug uses the
source heading, so inline formatting can differ from the reference.
Tables support colon alignment and backslash-escaped pipes. Nested link labels are unsupported.

## Offline checks

`drama check` uses the same parsed chapters as the renderer. It checks local
links against published chapter names, output pages, heading IDs and source
assets. It skips external URLs and code examples. Missing files listed in the
summary and broken inline targets produce line diagnostics and a nonzero exit.
Invalid configuration or malformed summaries can stop parsing early.

Local paths use literal filenames. Query strings and percent decoding are
unsupported. Fragment checks apply to generated chapters, including forward
references. The reference fixtures compare chapter order, link targets,
heading IDs and strong text. Unlike the reference theme, heading text has no
self-link, and navigation omits prefetch hints.

## Static reader

The build embeds the theme using Python 3. Generated books use only local
assets under `_drama/`. Reserve that directory for the reader. Chapters,
navigation and the system light or dark theme work without JavaScript.
When enabled, scripts add chapter search and basic keyword, number and
string highlighting. Search matches literal substrings, including code.
Run `sh tests/reader.sh` after building with Chromium on PATH. With chromedriver installed it also checks fragment history. The browser fixtures exercise
offline search, keyboard focus, highlighting and script-free navigation.

## Live preview

The Gleam watcher compares snapshots of the configuration and source tree
every 200 ms and waits for a stable sample before rebuilding. It hashes file
contents, so large asset trees increase disk reads. It never scans the
configured output directory as part of a valid source tree.

The OTP adapter runs the local Ada executable with `build` directly. The
private `DRAMA_PREVIEW_PATHS` environment variable asks the CLI to print the
validated source and output directories before rendering. The watcher changes
the served root only after a successful build. Reload notifications use a
same-origin WebSocket on `/_drama/reload`. Static builds do not connect to it.

## Includes and real books

Place `{{#include ../example.adb}}` on its own line, including inside a
code fence. Paths start at the chapter directory and must stay inside the
source tree. Symlinks are rejected. Use `:3` for line three, `:2:5` for an
inclusive range or `:3:` and `::5` for open ends. An invalid range or
missing file fails the build. Diagnostics for inserted text refer to the
directive line. Includes expand once. Nested directives, named regions,
inline substitutions, Rust-specific includes and playgrounds are unsupported.
Non-Markdown assets are published in full even if only some lines are shown.

Run `make test-books` with sibling checkouts of saeos, mess and yolo, or set
`PROJECTS` to their absolute parent directory. The test copies selected,
linked chapters into temporary books and checks navigation and rendering.
It does not modify those repositories or require them in the Nix sandbox.

## Executable examples

Use a fenced block with the exact info string `sh,test`. Plain `sh` blocks
are display only. Run `drama test` to list source locations without starting
a shell. Only `drama test --run` executes marked examples, in chapter order.
The first nonzero exit stops the run. An unclosed test fence stops discovery
before any example runs. Build, check and preview never run examples.

Each example runs in a fresh `sh -eu` process in the book directory. Examples
inherit your environment, permissions and filesystem access. There is no
sandbox or time limit. Review the whole book, including inserted files, before
opting in. Only run examples from trusted books.

## Extended Markdown

A leading metadata block between triple dashes is skipped if its first
non-comment entry looks like a key and value. DRAMA does not evaluate YAML,
read configuration from it or hide drafts based on it. Unclosed blocks remain
visible. Use list indentation for continuation paragraphs, and repeat quote
markers on quoted lines. Setext headings and definition terms use one line.

Use `~~removed~~`, `- [x] done`, `[label][key]`, bare HTTP(S) URLs and
angle-bracket email links. Link definitions take one line. Titles are ignored.
Footnotes support a named reference, a definition and indented paragraphs.
Definitions appear where written. Alert markers include NOTE, TIP, IMPORTANT,
WARNING, CAUTION, DANGER and EXPERIMENTAL. These are selected extensions, not full dialect support.

DRAMA accepts exact lowercase tags for `sub`, `sup`, `kbd`, `mark` and `br`
without attributes. Put `<details>`, a single-line `<summary>…</summary>`
and `</details>` on separate lines. Code remains literal.

Use `\(x^2\)` for inline math or `\[` and `\]` for display math. Use
a fence marked `mermaid` for a diagram. Nix pins KaTeX and Mermaid and the
builder copies the relevant assets and licenses into the book only when
needed. The reader renders math with trust disabled and diagrams in sandboxed
frames. Without scripts, readers see the source. Run `nix develop` again
after upgrading to make the new assets available to `make build`.

## Regression report

Run `make compatibility` inside the pinned Nix shell. It builds a temporary
chapter for each example from [CommonMark 0.31.2](https://spec.commonmark.org/0.31.2/)
and [cmark-gfm 0.29.0.gfm.13](https://github.com/github/cmark-gfm/blob/0.29.0.gfm.13/test/spec.txt).
The GFM corpus includes base examples and excludes two disabled cases.

| Corpus | Normalized matches | Differences |
| --- | ---: | ---: |
| CommonMark | 245 / 652 | 407 |
| cmark-gfm | 251 / 670 | 419 |

These are HTML comparisons, not conformance certificates. The comparison
removes the reader wrapper, generated heading IDs and selected formatting
differences such as line breaks between block tags. It preserves inline
spacing and code. The HTML policy, unsupported link titles, document paths,
multiline paragraphs and list continuations account for some differences.

Each baseline records matching example numbers in enabled corpus order.
Losing any recorded match fails CI. Run `python3 -B tests/corpus.py commonmark --verbose`
or substitute `gfm` to inspect differences. Only refresh a baseline with
`--write-baseline` after reviewing changes.

- `make test-stress` exercises an original mixed-syntax field notebook.
- `make test-commonmark` and `make test-gfm` run focused feature regressions.
- `make test-fuzz` generates 256 repeatable malformed chapters and times
  four long delimiter inputs. Each build has a ten-second timeout.
- `make prove` checks the SPARK Markdown and Scanner packages. GNATprove
  discharged all 32 checks, including first-match and absence guarantees
  for delimiter search. The quantified prefix invariant runs in proof only
  to avoid quadratic rescanning. The enclosing Ada parser remains unproved.

## Search index and themes

The embedded reader loads `_drama/index.js` before `reader.js`. It uses
no fetch requests. The reader accepts the original title, page and text
triples. New rows append a section table starting with version 1. Each
entry stores an anchor ID and two zero-based UTF-16 offsets into the
original plain text. The end offset is exclusive. Headings and the next
heading boundary delimit the section body. Drafts and homepage aliases
do not create extra rows.

Use the header and assets slots in custom templates. Style `#search`,
`#results a`, `#results mark`, `#results small` and `#results button`.
The reader writes excerpts as text. It uses browser grapheme segmentation
to preserve original spelling and avoid splitting characters. Without
Intl.Segmenter, complex Unicode matches may appear without a highlight.

Node.js runs the ranking tests in the development shell. Generated books
and the Ada CLI do not need it. See the [local benchmark](search-benchmark.md).

### Code listing markup

A simple language label or explicit caption adds a figure and figcaption
around the existing preformatted block. This changes the Ruby and C
examples in CommonMark (142 and 161) and GFM (112 and 131). The code
remains unchanged. See [Technical guides](../manual/src/technical.md).

## Input and publication failures

Write book.toml, SUMMARY.md, chapter text, included text and page templates
as UTF-8. Invalid sequences report the file and line. Binary assets are
copied without decoding.

On Linux a rebuild exchanges complete sibling directories with renameat2.
The destination filesystem must support atomic exchange. An unsupported
operation fails before replacing the old site. Keep the output directory
and its subdirectories writable. Do not modify output during publication.
The operation provides atomic visibility, without a power-loss durability
guarantee.

An interruption can leave a sibling named after the output with a
`.drama-tmp` suffix. Stop other builders and inspect both trees first.
The sibling may contain unfinished work or a previous publication. Move
it to a separate unused location for inspection before rebuilding. DRAMA
will not automatically adopt an existing staging directory.
