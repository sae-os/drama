# DRAMA

Documentation Rendering and Authoring with Markdown and Ada

DRAMA turns a Markdown chapter into a static HTML page. The Ada 2022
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
drama build
```

Open `book/index.html` in a browser. Edit `src/introduction.md` and rerun
`drama build` to replace the page. Use one to six hash marks followed by a
space for headings. Blank lines separate paragraphs. HTML is escaped.

`drama init` creates missing starter files and preserves existing files.
This first release uses fixed paths. It creates `book.toml` and
`src/SUMMARY.md` but does not read configuration or chapter lists yet.

## Development

Run these targets from the repository root inside the Nix shell.

- `make test` builds the CLI and tests it in temporary book directories.
- `make prove` runs GNATprove with Z3 on the SPARK Markdown package.
  It checks termination, runtime safety and result bounds for escaping
  and heading detection. Tests cover rendered output. File operations
  and CLI handling are outside the proof.
- `make hello` builds and runs both Ada and Gleam smoke tests.
- `make check` includes all three checks, tool versions and REUSE lint.
- `nix flake check` runs the checks from tracked sources in a Nix build.

## License

[GNU Affero General Public License v3.0 only](LICENSE). See [REUSE.toml](REUSE.toml)
for file coverage.
