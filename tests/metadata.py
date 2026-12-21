"""Offline publishing tests using a temporary book."""
from pathlib import Path
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()


def run(command, valid=True):
    result = subprocess.run([cli, command], cwd=root, capture_output=True, text=True)
    assert (result.returncode == 0) == valid, (command, result.stderr)


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    run("init")
    config = root / "book.toml"
    chapter = root / "src/introduction.md"
    base = '[book]\ntitle="Demo"\n[metadata]\nbase-url="https://example.org/docs"\n'
    for invalid in ('theme-color="bad"', 'author="a"\nauthor="b"', 'unknown="1"',
                    'base-url="https://other"', 'json-ld="yes"'):
        config.write_text(base + invalid)
        run("check", False)
    config.write_text('[social]\nopen-graph="on"')
    run("check", False)
    config.write_text(base)
    for invalid in ("image: ../secret", "published: 2026-02-30", "type: bogus"):
        chapter.write_text(f"---\n{invalid}\n---\n# One\n")
        run("check", False)
    chapter.write_text("---\ntype: article\n---\n# One\n")
    run("check")
    config.write_text(base + 'title-template="{missing}"')
    run("check", False)
    options = base + 'title-template="{page} | {book}"\nlanguage="en"\n'
    config.write_text(options)
    chapter.write_text('# First\n\nWhy?\n\nLearn &\nexplore.\n')
    run("build")
    output = root / "book"
    for name in ("index.html", "introduction.html"):
        html = (output / name).read_text()
        assert '<title>Introduction | Demo</title>' in html
        assert '<html lang="en">' in html
        assert '<link rel="canonical" href="https://example.org/docs/">' in html
        assert 'name="description" content="Why? Learn &amp; explore."' in html
