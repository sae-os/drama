"""Offline navigation contracts for both aliases and nested chapters."""
from pathlib import Path
import shutil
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

    template.write_text(layout + "{{tools}}")
    themed = config.read_text()
    run("build")
    assert "Page tools" not in page()
    repo = '[repository]\nurl="https://github.com/example/book"\n'
    revision = "a" * 40
    settings = repo + f'prefix="docs café"\nbranch="docs/new"\nrevision="{revision}"\n'
    config.write_text(themed + settings)
    run("build")
    path = "docs%20caf%C3%A9/src/guide/README.md"
    for html in (page(), page("guide/index.html")):
        for action in ("edit/docs/new", "commits/docs/new", "blob/" + revision):
            assert f'https://github.com/example/book/{action}/{path}"' in html
        assert "issues/new" in html
    config.write_text(themed + repo)
    run("build")
    assert "issues/new" in page() and "View source" not in page()
    saved = page()
    for invalid in ('url="http://github.com/a/b"', 'url="https://user@github.com/a/b"',
                    'url="https://github.com/a/b?x"', 'prefix="../book"',
                    'revision="abc"', 'branch="one/../two"', 'branch="main"'):
        config.write_text(themed + "[repository]\n" + invalid + "\n")
        for cmd in ("check", "build"):
            assert "book.toml:" in run(cmd, False)
        assert page() == saved

    wiki = base + """[reader]
layout="wiki"
header-link-label="A & B"
header-link-url="https://example.org/"
footer="A < B"
"""
    config.write_text(wiki + settings)
    run("check")
    run("build")
    assert 'class="wiki-layout"' in page()
    assert 'class="chapters-rail"' in page() and 'class="page-rail"' in page()
    assert 'A &amp; B</a>' in page()
    assert '<footer>A &lt; B</footer>' in page()
    assert "Page tools" in page()
    assert "On this page" in page()
    config.write_text(wiki + '[theme]\ndirectory="skin"\n')
    run("build")
    assert "wiki-layout" not in page()
    assert page().count('class="chapters"') == 1
    for bad in ('layout="wide"', 'layout="wiki"\nlayout="wiki"',
                'header-link-label="Only"', 'header-link-url="javascript:alert(1)"',
                'header-link-url="https://me@example.org"'):
        config.write_text(base + "[reader]\n" + bad + "\n")
        assert "book.toml:" in run("check", False)

    config.write_text(wiki + settings)
    run("build")
    replica = root / "replica"
    shutil.copytree(src, replica / "src")
    shutil.copyfile(config, replica / "book.toml")
    subprocess.run([cli, "build"], cwd=replica, check=True)

    def files(directory):
        return {p.relative_to(directory): p.read_bytes()
                for p in directory.rglob("*") if p.is_file()}

    assert files(replica / "book") == files(root / "book")

# Exercise multiple output chunks, directory changes, escaped labels and
# current-page markers at both ends of a long shared menu.
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    run("init")
    src = root / "src"
    (src / "sub").mkdir()
    names = ["sub/start"] + [f"chapter{i}" for i in range(260)] + ["sub/end"]
    (src / "SUMMARY.md").write_text("".join(f"- [A & B {i}]({name}.md)\n"
                                             for i, name in enumerate(names)))
    for name in names:
        (src / (name + ".md")).write_text("# Guide\n")
    run("build")
    for i, name in enumerate(names):
        content = page(name + ".html")
        prefix = "../" if "/" in name else ""
        assert content.count('aria-current="page"') == 1
        assert f'aria-current="page" href="{prefix}{name}.html">A &amp; B {i}</a>' in content
        assert f'href="{prefix}sub/end.html"' in content

# Linked parts are references, never extra chapters. No scripts are needed.
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    run("init")
    src = root / "src"
    (root / "book.toml").write_text('[book]\ntitle="A & B"\n[reader]\nlayout="wiki"\n')
    (src / "guide").mkdir()
    (src / "guide/README.md").write_text("# Start\n\n## Installation\n")
    (src / "guide/child.md").write_text("# Child\n")
    summary = src / "SUMMARY.md"
    text = """# Summary
- [Home](introduction.md)
# [Read & learn](guide/README.md#installation)
- [Guide](guide/README.md)
  - [Child](guide/child.md)
# [Help](introduction.md)
- [Support](support.md)
"""
    (src / "support.md").write_text("# Support\n")
    summary.write_text(text)
    run("check")
    run("build")
    assert trail("index.html") == '<li aria-current="page">Home</li>'
    assert trail("guide/child.html") == (
        '<li><a href="../index.html">A &amp; B</a></li>'
        '<li><a href="../guide/index.html#installation">Read &amp; learn</a></li>'
        '<li><a href="../guide/index.html">Guide</a></li>'
        '<li aria-current="page">Child</li>')
    assert 'href="introduction.html">Help</a>' in trail("support.html")
    assert 'rel="next" href="guide/index.html"' in page()
    before = page("guide/child.html")
    (src / "unlisted.md").write_text("# Unpublished\n")
    for target in ("guide/README.md#missing", "guide/README.md#", "unlisted.md",
                   "missing.md", "https://example.org/a.md", "../escape.md",
                   "guide/README.md?query", "#installation", ""):
        summary.write_text(text.replace("guide/README.md#installation", target))
        for command in ("check", "build"):
            run(command, False)
        assert page("guide/child.html") == before
