"""Inject filesystem failures only inside an isolated book."""
import os
from pathlib import Path
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()


def run(command, ok=True):
    result = subprocess.run([cli, command], cwd=root, capture_output=True, timeout=15)
    assert (result.returncode == 0) == ok, (command, result.stderr)
    if not ok:
        assert result.stderr.startswith(b"drama:")


def snapshot():
    return {p.relative_to(book): (p.read_bytes() if p.is_file() else None)
            for p in book.rglob("*")}


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    run("init")
    run("build")
    book = root / "book"
    staging = root / "book.drama-tmp"
    assets = book / "_drama"
    prior = snapshot()
    (root / "src/introduction.md").write_text("# New version\n")
    if os.geteuid() != 0:
        assets.chmod(0o555)
        try:
            for action in ("build", "clean"):
                run(action, False)
                assert snapshot() == prior and not staging.exists()
        finally:
            assets.chmod(0o755)

    staging.mkdir()
    sentinel = staging / "private"
    sentinel.write_bytes(b"mine")
    run("build", False)
    assert sentinel.read_bytes() == b"mine" and snapshot() == prior
    sentinel.unlink()
    staging.rmdir()

    marker = book / ".drama-files"
    marker.write_text("stale\n")
    stale = snapshot()
    run("build", False)
    assert snapshot() == stale
    marker.write_bytes(prior[Path(".drama-files")])
    link = book / "unmanaged"
    link.symlink_to(root / "src")
    run("build", False)
    assert link.is_symlink() and (link / "introduction.md").read_text() == "# New version\n"
    link.unlink()
    collision = root / "src/index.html"
    collision.write_text("occupied")
    run("build", False)
    assert snapshot() == prior and not staging.exists()
    collision.unlink()
    run("build")
    assert b"New version" in (book / "index.html").read_bytes() and not staging.exists()
