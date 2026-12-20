"""Offline navigation contracts for both aliases and nested chapters."""
from pathlib import Path
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()


def run(command, valid=True):
    result = subprocess.run([cli, command], cwd=root, capture_output=True, text=True)
    assert (result.returncode == 0) == valid, result.stderr
    return result.stderr


def page(path="index.html"):
    return (root / "book" / path).read_text()


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    run("init")
    src = root / "src"
    (src / "guide").mkdir()
    (src / "SUMMARY.md").write_text("""# Getting started
- [First](guide/README.md)
  - [Draft]()
    - [Child](intro.md)
  - [Sibling](other.md)
# Reference
- [Last](end.md)
""")
    for name in ("guide/README", "intro", "other", "end"):
        (src / (name + ".md")).write_text("# Example\n")
    run("build")
    assert 'rel="next" href="intro.html"' in page()
    assert 'rel="next" href="../intro.html"' in page("guide/index.html")
    assert 'rel="prev" href="guide/index.html"' in page("intro.html")
    assert 'rel="next" href="end.html"' in page("other.html")
    assert 'rel="next"' not in page("end.html")
    assert page().count('aria-current="page"') == 1
