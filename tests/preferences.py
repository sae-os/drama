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
