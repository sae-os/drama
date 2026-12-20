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

    skin = root / "skin"
    skin.mkdir()
    config = root / "book.toml"
    base = config.read_text()
    config.write_text(base + '[theme]\ndirectory="skin"\n')
    template = skin / "page.html"
    layout = ("<title>{{title}}</title>{{assets}}{{header}}{{navigation}}"
              "{{breadcrumbs}}{{article}}{{outline}}")
    template.write_text(layout)
    (src / "intro.md").write_text(
        "# Café\n\n#### **Nested**\n\n## Nested\n\n# New\n\n~~~\n# hidden\n~~~\n")
    (src / "end.md").write_text("No headings.\n")
    run("build")

    def trail(path):
        return page(path).split('<ol>')[1].split('</ol>')[0]

    assert 'href="guide/index.html">First</a></li><li>Draft' in trail("intro.html")
    assert 'Draft' not in trail("other.html")
    assert 'Getting started' not in trail("end.html")
    assert 'Reference' in trail("end.html")
    assert 'On this page' not in page("end.html")
    outline = page("intro.html").split('class="outline">')[1]
    assert 'Café</a><ul>' in outline and 'hidden' not in outline
    assert 'Nested</a></li></ul></li>' in outline
    assert outline.count('Nested</a>') == 2
    assert outline.count('<ul>') == outline.count('</ul>') == 2
    template.write_text(layout + "{{breadcrumbs}}")
    assert "duplicate slot" in run("check", False)
    template.write_text(layout)
