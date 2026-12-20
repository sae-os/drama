# DRAMA

Documentation Rendering and Authoring with Markdown and Ada

DRAMA turns Markdown chapters into static HTML pages. The Ada 2022
core builds books independently of Erlang. An optional Gleam server
provides a local preview.

See [Technical guides](manual/src/technical.md) for captioned examples, callouts,
section numbering and pinned source links.

[Reader preferences](manual/src/appearance.md) covers palettes, accent colors,
text size and reading width.

## Build your first book

From the repository root on x86-64 Linux with Nix flakes enabled, run

```sh
nix develop
make build
export PATH="$PWD/core/bin:$PATH"
mkdir my-book
cd my-book
drama init
drama check
drama build
```

Open `book/index.html` in a browser. Edit `src/SUMMARY.md` to list chapters and rerun
`drama build` to rebuild the book. Use one to six hash marks followed by a
space for headings. Blank lines separate paragraphs. Most HTML is escaped. See the [supported tags](docs/compatibility.md#extended-markdown).
Lists, quotes, fenced code, emphasis, links, images and pipe tables are supported.

`drama init` creates missing starter files and preserves existing files.
See [supported settings](docs/compatibility.md) to change the title or paths.

Run `drama check` to find missing chapters, assets and heading anchors. It
reports local problems by file and line without fetching URLs or changing
the output. You can still build a draft with unresolved inline links.

Use `drama clean` to remove generated output. Keep personal files outside
the output directory. If upgrading from Stage 1, move the old output aside
before building so DRAMA can create its file list.

Use the left and right arrow keys to change chapters. Press `/` to search
across titles, headings and code, Enter to open the first match and Escape to clear it.
Reading and chapter links work with JavaScript disabled.
See [offline search](manual/src/search.md) for result ordering and keyboard shortcuts.

For a wiki layout, add `layout = "wiki"` under `[reader]` in `book.toml`.
See [reader navigation](manual/src/navigation.md) for breadcrumbs and GitHub links.

See [local themes](manual/src/themes.md) for custom CSS, branding and HTML templates.

## Code examples

Mark a shell fence with `sh,test`. Use `drama test` to list examples.
Only use `drama test --run` with trusted books and includes. It executes
shell code with your permissions in the book directory.

## Local preview

Run `make preview` in the repository root inside the Nix shell. From your
book directory, run `drama serve` to build and open a listener on
`http://127.0.0.1:8000/`. Use `--port 0` for a free port or `--port 8080`
for a specific port. Stop the preview with Ctrl+C. Only the generated
directory is served. Hidden paths and symlinks are rejected.

After startup, the server watches `book.toml` and the source tree and any configured theme directory. It groups
rapid saves, runs one build at a time and reloads connected browsers after
a successful build. If a chapter fails, fix it and save again. The server
keeps running. The WebSocket client is added only to preview responses.

## Packages and manual

On x86-64 Linux, `nix build` and `nix build .#core` produce the standalone
CLI. Use `nix build .#preview` for the CLI with the Gleam preview helper
and Erlang runtime. Run `./result/bin/drama --help` after either build.

Run `nix build .#manual` and open `result/index.html` to read the
[manual](manual/src/SUMMARY.md). Inside the development shell, `make manual`
builds it in `manual/book/`. `make reproducible` compares SHA-256 hashes
from two clean manual builds.

## Development

Run `make test-stress` for the [field notebook](tests/field-notes.md) and
`make compatibility` for the [upstream comparison](docs/compatibility.md#regression-report).

Run these targets from the repository root inside the Nix shell.

- `make test` builds the CLI and tests it in temporary book directories.
- `make prove` runs GNATprove with Z3 on the SPARK Markdown and Scanner packages.
  It checks termination, runtime safety and result bounds for escaping
  and heading detection, plus scanner bounds and progress. Tests cover rendered output. File operations
  and CLI handling are outside the proof.
- `make hello` builds and runs both Ada and Gleam smoke tests.
- `make check` includes preview integration tests, the checks above, reproducibility, tool versions and REUSE lint.
- `nix flake check` runs the checks from tracked sources in a Nix build.

## License

[GNU Affero General Public License v3.0 only](LICENSE). See [REUSE.toml](REUSE.toml)
for file coverage.

### Local qualification

See [reader qualification](docs/qualification.md) for browser requirements,
repeatable stress tests, benchmark commands and measurements. Run large
books on disk with enough space for both versions of the generated site.
