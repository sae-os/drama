# DRAMA

Documentation Rendering and Authoring with Markdown and Ada

DRAMA is a static documentation generator for Markdown. The SPARK Ada core
will render chapters as HTML without requiring a BEAM runtime. A separate
Gleam preview server will reload the browser as you edit.

## Development setup

The development environment is ready. The CLI is still in development.

On x86-64 Linux with Nix flakes enabled, run the following from the repository root.

```sh
nix develop
make check
```

Run `make hello` to compile and run both Hello World programs in a temporary
directory. `make check` also verifies that each prints exactly `Hello, world!`
followed by a newline.

The shell supplies GNAT, GPRbuild, GNATprove, Gleam, Erlang, Rebar3, Git,
Make and REUSE. Run `make lint` for licensing alone. Run `nix flake check`
to check the tracked source in a Nix build. During initial setup, before
adding files to Git, use `nix flake check "path:$PWD"` in a clean tree.

## License

[GNU Affero General Public License v3.0 only](LICENSE). See [REUSE.toml](REUSE.toml)
for file coverage.
