# DRAMA

Documentation Rendering and Authoring with Markdown and Ada

DRAMA turns Markdown chapters into static HTML pages. The Ada 2022
executable runs independently of Erlang. The Gleam preview server is still
at the Hello World stage.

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
space for headings. Blank lines separate paragraphs. HTML is escaped.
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
across the book, Enter to open the first match and Escape to clear it.
Reading and chapter links work with JavaScript disabled.

## Development

Run these targets from the repository root inside the Nix shell.

- `make test` builds the CLI and tests it in temporary book directories.
- `make prove` runs GNATprove with Z3 on the SPARK Markdown and Scanner packages.
  It checks termination, runtime safety and result bounds for escaping
  and heading detection, plus scanner bounds and progress. Tests cover rendered output. File operations
  and CLI handling are outside the proof.
- `make hello` builds and runs both Ada and Gleam smoke tests.
- `make check` includes all three checks, tool versions and REUSE lint.
- `nix flake check` runs the checks from tracked sources in a Nix build.

## License

[GNU Affero General Public License v3.0 only](LICENSE). See [REUSE.toml](REUSE.toml)
for file coverage.
