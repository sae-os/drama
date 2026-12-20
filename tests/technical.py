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
