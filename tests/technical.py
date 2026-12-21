"""Integration tests for article rendering and the shared Markdown parser."""
from pathlib import Path
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()
fixture = Path(__file__).with_name("technical.md").read_text()


def run(*args, ok=True):
    result = subprocess.run([cli, *args], cwd=root, capture_output=True, text=True)
    assert (result.returncode == 0) == ok, (args, result.stderr)
    return result.stdout if ok else result.stderr


def render(text):
    chapter.write_text(text)
    run("check")
    run("build")
    return page.read_text()


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    run("init")
    src = root / "src"
    chapter = src / "introduction.md"
    page = root / "book/index.html"
    index = root / "book/_drama/index.js"
    config = root / "book.toml"
    base = config.read_text()
    (src / "SUMMARY.md").write_text("- [Guide](introduction.md)\n- [Notes](notes.md)\n")
    (src / "notes.md").write_text("# Details\n")
    html = render(fixture)
    assert 'href="notes.html#details"' in html and 'href="#fn-details"' in html
    for kind in ("WARNING", "EXPERIMENTAL", "DANGER"):
        assert f'<blockquote data-alert="{kind}"><strong class="alert">{kind}</strong>' in html
    html = render("> [!TIP]\n> First\n> second\n> [!NOTE]\n> - List\n\nAfter\n\n"
                  "> > [!IMPORTANT]\n> > Nested\n\n> [!CAUTION]\n> ~~~\n> [!DANGER]\n> ~~~\n\n"
                  "[!DANGER]\n\n> [!UNKNOWN]\n")
    assert html.count('data-alert=') == 4
    assert html.count("<blockquote") == html.count("</blockquote>")
    assert 'data-alert="DANGER"' not in html and "[!UNKNOWN]" in html
    assert "</blockquote><p>After" in html

    for token, label in (("sh", "Shell"), ("bash", "Bash"), ("rust", "Rust"),
                         ("haskell", "Haskell"), ("odd-lang", "odd-lang")):
        html = render(f"~~~{token}\nexample\n~~~\n")
        assert f'<figcaption><span class="language">{label}</span></figcaption>' in html
        assert "<pre><code>example\n</code></pre>" in html
    html = render(fixture)
    assert '<span class="language">TOML</span>book.toml</figcaption>' in html
    assert 'book.toml' in index.read_text()
    assert run("test").count("sh,test") == 1
    html = render('> ```odd-lang caption="例 <img> & **literal**"\n> x\n> ```\n\n'
                  '~~~caption="plain"\ny\n~~~\n\n~~~text ignored\nz\n~~~\n\n~~~c++\nw')
    assert "例 &lt;img&gt; &amp; **literal**" in html
    assert "<figcaption>plain</figcaption>" in html
    assert html.count('<figure class="listing">') == html.count("</figure>") == 3
    assert "<pre><code>z\n</code></pre>" in html
    assert 'class="language">C++' in html
    html = render('~~~  caption="no language"\nx\n~~~\n\n~~~ sh caption="commands"\ny\n~~~\n')
    assert "<figcaption>no language</figcaption>" in html
    assert "</span>commands</figcaption>" in html
    for info in ('sh caption=""', 'sh caption="a" caption="b"', 'sh caption="bad',
                 'caption=oops', 'sh,test caption="x"', 'mermaid caption="x"'):
        chapter.write_text(f"# X\n~~~{info}\ntouch sentinel\n~~~\n")
        for command in ("check", "build", "test"):
            assert "introduction.md:2:" in run(command, ok=False)
        assert page.read_text() == html and not (root / "sentinel").exists()

    import re
    wiki = base + '\n[reader]\nlayout = "wiki"\n'
    config.write_text(wiki)
    text = "# Top\n### 重複\n### 重複\n## *Other*\n# End\n\nBody[^x]\n\n[^x]: Detail\n"
    before = render(text)
    saved = index.read_bytes()
    numbered = wiki + 'section-numbering = "on"\n'
    config.write_text(numbered)
    html = render(text)
    numbers = r'<span class="section-number">([.0-9]+)</span>'
    assert re.findall(numbers, html) == ["1", "1.1", "1.2", "1.3", "2"] * 2
    assert re.sub(numbers + " ", "", html) == before
    assert index.read_bytes() == saved
    assert re.findall(numbers, (page.parent / "notes.html").read_text()) == ["1", "1"]
    assert re.findall(numbers, render("###### Deep\n## Next\n")) == ["1", "2"] * 2
    for setting in ('"bad"', '"on"\nsection-numbering = "off"'):
        config.write_text(wiki + "section-numbering = " + setting + "\n")
        run("check", ok=False)

    revision = "0123456789abcdef" * 2 + "01234567"
    repository = ('[repository]\nurl="https://github.com/a/b"\nprefix="my docs"\n'
                  f'revision="{revision}"\n')
    enable = '[reader]\nsource-metadata="on"\n'
    date = 'updated="2000-02-29"\n'
    for fields in ("", date, repository, date + repository):
        config.write_text(base + enable + fields)
        html = render("# Page\n")
        assert ('class="source-metadata"' in html) == bool(fields)
        assert ('Edition <time datetime="2000-02-29">' in html) == (date in fields)
        assert (f'title="{revision}">{revision[:12]}</a>' in html) == (repository in fields)
    assert f'/blob/{revision}/my%20docs/src/introduction.md' in html
    saved = index.read_bytes()
    import os
    import shutil
    other = root / "other"
    shutil.copytree(src, other / "src")
    shutil.copy(config, other)
    os.utime(other / "src/introduction.md", (1000, 1000))
    subprocess.run([cli, "build"], cwd=other, env=dict(os.environ, TZ="UTC+9"), check=True)
    assert (other / "book/index.html").read_bytes() == page.read_bytes()
    config.write_text(base + "[reader]\n" + date + repository)
    assert "source-metadata" not in render("# Page\n")
    assert index.read_bytes() == saved
    for bad in ("1900-02-29", "0000-01-01", "2024-04-31", "2024-1-1", "2025-13-00", "x"):
        config.write_text(base + enable + f'updated="{bad}"\n')
        for command in ("check", "build"):
            assert "YYYY-MM-DD" in run(command, ok=False)
    for bad in (date * 2, 'source-metadata="off"\n', 'updated="2024-02-29"\nupdated="2024-03-01"\n'):
        config.write_text(base + enable + bad)
        run("check", ok=False)
    skin = root / "skin"
    skin.mkdir()
    template = skin / "page.html"
    slots = "{{title}}{{assets}}{{header}}{{navigation}}{{article}}{{metadata}}"
    template.write_text(slots)
    config.write_text(base + '[reader]\n' + date + '[theme]\ndirectory="skin"\n')
    assert "source-metadata" in render("# Custom\n")
    template.write_text(slots + "{{metadata}}")
    for command in ("check", "build"):
        run(command, ok=False)

    # Per-page frontmatter status and updated date.
    config.write_text(base + enable)
    html = render("---\nstatus: stub\nupdated: 2026-12-20\n---\n\n# Draft Page\n")
    assert 'Edition <time datetime="2026-12-20">2026-12-20</time>' in html
    styles = (index.parent / "reader.css").read_text()
    assert "aside.article-status strong::before" in styles
    for kind, label, icon in (
        ("stub", "Stub article", "file"),
        ("draft", "Draft", "pencil"),
        ("incomplete", "Incomplete", "file-pen-line"),
        ("deprecated", "Deprecated", "archive"),
    ):
        html = render(f"---\nstatus: {kind}\n---\n\n# P\n")
        assert (f'<aside class="article-status" data-status="{kind}" role="note">'
                f'<strong>{label}</strong> This article') in html
        assert f'aside.article-status[data-status="{kind}"] {{ --alert-icon: var(--icon-{icon}) }}' in styles
        assert f'--icon-{icon}: url("data:image/svg+xml;base64,' in styles
    assert 'class="article-status"' not in render("# Plain\n")
    for bad_fm in ("status: bogus\n", "updated: 2026-99-99\n"):
        chapter.write_text(f"---\n{bad_fm}---\n\n# Bad\n")
        for command in ("check", "build"):
            run(command, ok=False)

    # Every distributed stylesheet carries the original notices and icons.
    import base64
    vendor = Path("vendor/lucide")
    css = (index.parent / "reader.css").read_text()
    assert (vendor / "NOTICE").read_text() in css
    for icon in vendor.glob("*.svg"):
        assert base64.b64encode(icon.read_bytes()).decode() in css
