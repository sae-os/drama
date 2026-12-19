# Book compatibility

The Nix lock pins mdBook 0.5.4 as a test reference. DRAMA runs independently.
The configuration reader accepts a subset of TOML, with one setting per line.

| Setting | Default | Behaviour |
| --- | --- | --- |
| `[book] title` | My Book | Escaped in the HTML title |
| `[book] src` | src | Relative chapter directory |
| `[build] build-dir` | book | Relative output directory |
| Other keys | Ignored | Single-line assignments only |

Use single or double quoted strings without escapes. Invalid supported values
and duplicate keys report the configuration line. Directory paths must be
disjoint and relative, without symlinks, empty components, dot or parent steps.
