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

    html = render(fixture)
    assert '<span class="language">toml</span>book.toml</figcaption>' in html
    assert 'book.toml' in index.read_text()
    assert run("test").count("sh,test") == 1
    html = render('> ```odd-lang caption="例 <img> & **literal**"\n> x\n> ```\n\n'
                  '~~~caption="plain"\ny\n~~~\n\n~~~text ignored\nz\n~~~\n\n~~~c++\nw')
    assert "例 &lt;img&gt; &amp; **literal**" in html
    assert "<figcaption>plain</figcaption>" in html
    assert html.count('<figure class="listing">') == html.count("</figure>") == 3
    assert "<pre><code>z\n</code></pre>" in html
    assert 'class="language">c++' in html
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
