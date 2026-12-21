"""Check generated JS data without running book scripts."""
import json
from pathlib import Path
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()


def build(root):
    subprocess.run([cli, "init"], cwd=root, check=True)
    src = root / "src"
    (src / "sub").mkdir()
    (src / "SUMMARY.md").write_text(
        '- [Guide](sub/README.md)\n- [Draft]()\n- [Other](intro.md)\n')
    (src / "sub/README.md").write_text(
        '🌍 Before\n\n# Café **使用**\n\n~~~\ngetpgrp()\n~~~\n\n'
        '## Again\n\nX\n\n## Again\n\n[^x]: Note\n')
    (src / "intro.md").write_text('Plain "text" with \\example.\n')
    subprocess.run([cli, "build"], cwd=root, check=True)
    return (root / "book/_drama/index.js").read_text()


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    other = root / "other"
    other.mkdir()
    data = build(root)
    assert data == build(other)
    guide, intro = json.loads(data.split(" = ", 1)[1].replace(",\n];", "]"))
    title, path, body, (version, *sections) = guide
    assert (title, path, version) == ("Guide", "sub/index.html", 1)
    assert "getpgrp()" in body and intro[3] == [1]
    raw = body.encode("utf-16-le")
    assert [raw[a*2:b*2].decode("utf-16-le") for _, a, b in sections] == [
        "Café 使用", "Again", "Again"]
    assert len({item[0] for item in sections}) == 3
    for anchor, _, _ in sections:
        assert f'id="{anchor}"' in (root / "book" / path).read_text()

    config = root / "book.toml"
    base = config.read_text() + "\n[search]\n"
    config.write_text(base + "fuzzy = false\nsuggestions = false\nmax-results = 3 # pages\n")
    subprocess.run([cli, "build"], cwd=root, check=True)
    html = (root / "book/sub/index.html").read_text()
    for attr in ['data-fuzzy="false"', 'data-suggestions="false"', 'data-max-results="3"']:
        assert attr in html
    for invalid in ["max-results = 0", "max-results = 101", "max-results = -2",
                    "max-results =", "fuzzy = yes", "suggestions = true\nsuggestions = false",
                    "other = true"]:
        config.write_text(base + invalid + "\n")
        result = subprocess.run([cli, "check"], cwd=root, capture_output=True)
        assert result.returncode and b"book.toml" in result.stderr, invalid
