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

    # Custom --output directory and custom 404.html error page.
    errors = root / "src/errors"
    errors.mkdir()
    (errors / "404.md").write_text("# 404 — Not found\n\nReturn to [home](../introduction.md).\n")
    cfg = root / "book.toml"
    cfg_base = cfg.read_text()
    cfg.write_text(cfg_base + '\n[errors]\nnot-found = "errors/404.md"\n')
    run("check")
    dist = root / "dist"
    res = subprocess.run([cli, "build", "--output", "dist"], cwd=root, capture_output=True, text=True)
    assert res.returncode == 0, res.stderr
    assert (dist / "index.html").is_file() and (dist / "404.html").is_file()
    not_found_html = (dist / "404.html").read_text()
    assert "<title>404 &mdash; " in not_found_html
    assert 'href="/_drama/reader.css"'  in not_found_html
    assert 'src="/_drama/reader.js"' in not_found_html
    assert 'href="/index.html"' in not_found_html
    assert 'href="/introduction.html"' in not_found_html
    assert 'aria-current="page"' not in not_found_html
    assert "404 — Not found" not in (dist / "_drama/index.js").read_text()
    bad_out = subprocess.run([cli, "build", "--output", "../escape"], cwd=root, capture_output=True)
    assert bad_out.returncode != 0
    bad_src = subprocess.run([cli, "build", "--output", "src"], cwd=root, capture_output=True)
    assert bad_src.returncode != 0
    cfg.write_text(cfg_base + '\n[errors]\nnot-found = "errors/missing.md"\n')
    bad_nf = subprocess.run([cli, "check"], cwd=root, capture_output=True, text=True)
    assert bad_nf.returncode != 0 and "missing not-found page" in bad_nf.stderr
