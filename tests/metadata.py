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
    social = '[social]\nopen-graph="on"\nx-card="summary_large_image"\n'
    config.write_text(options + social + 'image="card file.png"')
    run("check", False)
    (root / "src/card file.png").write_bytes(b"fixture")
    chapter.write_text('---\nsocial-title: A & B\ndescription: "My guide"\n---\n# First\n')
    run("build")
    html = (output / "index.html").read_text()
    assert 'property="og:title" content="A &amp; B"' in html
    assert 'name="twitter:card" content="summary_large_image"' in html
    assert html.count('https://example.org/docs/card%20file.png') == 2
    chapter.write_text("---\nstatus: draft\n---\n# Private\n")
    run("build")
    html = (output / "index.html").read_text()
    assert "noindex" in html and "og:title" not in html
    import json
    import re

    config.write_text(options + 'json-ld="on"\nauthor="Team"\nauthor-type="Organization"\n[reader]\nlayout="wiki"\n' + social)
    (root / "src/SUMMARY.md").write_text("- [Home](introduction.md)\n- [Guide](guide.md)\n")
    guide = root / "src/guide.md"
    guide.write_text('---\ntype: article\npublished: 2026-01-01\n'
                     'description: λ </script> "example"\\test\n---\n# Guide\n')
    run("build")
    html = (output / "guide.html").read_text()
    data, = re.findall('<script type="application/ld\\+json">(.*?)</script>', html)
    site, article, crumbs = json.loads(data)["@graph"]
    assert article["description"] == 'λ </script> "example"\\test'
    assert article["author"]["@type"] == "Organization"
    assert article["@type"] == "TechArticle" and "dateModified" not in article
    assert site["@id"] == article["isPartOf"]["@id"]
    assert [i["name"] for i in crumbs["itemListElement"]] == ["Demo", "Guide"]
    assert 'application/ld+json' not in (output / "index.html").read_text()
    import xml.etree.ElementTree as ET

    discovery = '[discovery]\nsitemap="on"\nrobots-txt="on"\n'
    config.write_text(options + discovery)
    run("build")
    sitemap = output / "sitemap.xml"
    assert [e.text for e in ET.parse(sitemap).iterfind(".//{*}loc")] == [
        "https://example.org/docs/guide.html"]
    assert "Sitemap: https://example.org/docs/sitemap.xml" in (output / "robots.txt").read_text()
    chapter.write_text("# Home\n")
    guide.write_text("---\nrobots: NoIndex,follow\n---\n# Guide\n")
    run("build")
    assert [e.text for e in ET.parse(sitemap).iterfind(".//{*}loc")] == [
        "https://example.org/docs/"]
