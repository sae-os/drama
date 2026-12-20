"""Reader configuration and generated markup contracts."""
from pathlib import Path
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()


def run(command, valid=True):
    result = subprocess.run([cli, command], cwd=root, capture_output=True)
    assert (result.returncode == 0) == valid, result.stderr


def build(settings="", valid=True):
    config.write_text(base + "\n[reader]\n" + settings + "\n")
    for command in ("check", "build"):
        run(command, valid)
    if valid:
        return (root / "book/index.html").read_text()


with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    run("init")
    config = root / "book.toml"
    base = config.read_text()
    assert 'name="drama-palette" content="system"' in build()
    index = root / "book/_drama/index.js"
    original = index.read_bytes()
    for palette in ("system", "light", "dark", "black"):
        assert f'name="drama-palette" content="{palette}"' in build(f'palette="{palette}"')
        assert index.read_bytes() == original
    build('palette="invalid"', False)
    build('palette="light"\npalette="dark"', False)

    assert 'name="drama-accent-customizable"' not in build()
    assert 'name="drama-accent-customizable"' not in build('can_customize_accent_color="off"')
    assert 'name="drama-accent-customizable" content="on"' in build('can_customize_accent_color="on"')
    build('can_customize_accent_color="yes"', False)
    build('can_customize_accent_color="on"\ncan_customize_accent_color="off"', False)

    def build_raw(extra, valid=True):
        config.write_text(base + "\n" + extra + "\n")
        for command in ("check", "build"):
            run(command, valid)
        if valid:
            return (root / "book/index.html").read_text()

    html = build_raw('[appearance]\nallow-accent="on"\nallow-palette="off"\nallow-font-size="off"\nallow-width="off"')
    assert 'name="drama-accent-customizable" content="on"' in html
    assert 'name="drama-allow-palette" content="off"' in html
    assert 'name="drama-allow-size" content="off"' in html
    assert 'name="drama-allow-width" content="off"' in html
    build_raw('[appearance]\nunknown="on"', False)
    build_raw('[reader]\ncan_customize_accent_color="on"\n[appearance]\nallow-accent="off"', False)

    panel = '<details id="appearance" hidden>'
    book = build()
    assert panel in book.split("</header>")[0]
    assert panel in (root / "book/introduction.html").read_text()
    wiki = build('layout="wiki"')
    assert "<title>Introduction &mdash; " in wiki
    assert wiki.count(panel) == 1 and panel in wiki.split('class="page-rail"')[1]
    skin = root / "skin"
    skin.mkdir()
    template = skin / "page.html"
    settings = '[theme]\ndirectory="skin"'
    slots = "{{title}}{{assets}}{{header}}{{navigation}}{{article}}"
    template.write_text(slots)
    assert panel not in build(settings)
    template.write_text(slots + "{{appearance}}")
    assert build(settings).count(panel) == 1
    template.write_text(slots + "{{appearance}}" * 2)
    build(settings, False)
