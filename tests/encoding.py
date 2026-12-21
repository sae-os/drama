"""Reject malformed author text without damaging previously rendered pages."""
from pathlib import Path
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()
with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    subprocess.run([cli, "init"], cwd=root, check=True)
    chapter = root / "src/introduction.md"
    chapter.write_bytes("# 雪 🌍\r\n{{#include sample.txt}}\r\n".encode())
    sample = root / "src/sample.txt"
    sample.write_text("café\n\u0800\ud7ff\U00010000\U0010ffff\n")
    config = root / "book.toml"
    with config.open("a") as file:
        file.write('\n[theme]\ndirectory="skin"\n')
    skin = root / "skin"
    skin.mkdir()
    template = skin / "page.html"
    template.write_text("{{title}}{{assets}}{{header}}{{navigation}}{{article}}\n")
    subprocess.run([cli, "build"], cwd=root, check=True)
    page = root / "book/index.html"
    good = page.read_bytes()
    assert "雪 🌍" in good.decode() and "café" in good.decode()
    for path in (chapter, sample, config, template, root / "src/SUMMARY.md"):
        original = path.read_bytes()
        for bad in (b"\xff", b"\xc0\x80", b"\xf0\x80\x80\x80", b"\xed\xa0\x80",
                    b"\xe0\x9f\xbf", b"\xe2\x82", b"\xf4\x90\x80\x80", b"\x80"):
            path.write_bytes(original + bad + b"\n")
            for cmd in ("check", "build"):
                result = subprocess.run([cli, cmd], cwd=root, capture_output=True, timeout=10)
                assert result.returncode == 1 and b"invalid UTF-8" in result.stderr, result
                assert path.name.encode() in result.stderr and page.read_bytes() == good
        path.write_bytes(original)
