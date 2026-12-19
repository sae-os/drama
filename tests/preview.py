"""Exercise the real CLI on an ephemeral loopback port."""
from http.client import HTTPConnection
from pathlib import Path
import select
import subprocess
import tempfile

cli = Path("core/bin/drama").resolve()


def request(path, method="GET"):
    conn = HTTPConnection("127.0.0.1", port, timeout=4)
    try:
        conn.request(method, path)
        response = conn.getresponse()
        return response.status, response.getheader("Content-Type"), response.read()
    finally:
        conn.close()


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    subprocess.run([cli, "init"], cwd=root, check=True)
    src = root / "chapters"
    (root / "src").rename(src)
    config = root / "book.toml"
    config.write_text('[book]\nsrc="chapters"\n[build]\nbuild-dir="out/site"\n')
    (src / "space name.png").write_bytes(b"\x00\xff")
    server = subprocess.Popen(
        [cli, "serve", "--port", "0"], cwd=root, stdout=subprocess.PIPE, text=True
    )
    try:
        assert select.select([server.stdout], [], [], 12)[0], "preview startup timeout"
        line = server.stdout.readline().strip()
        assert line.startswith("DRAMA preview http://127.0.0.1:"), line
        port = int(line.rstrip("/").split(":")[-1])
        assert b"Welcome to your book" in request("/")[2]
        assert request("/index.html?q=test", "HEAD") == (200, "text/html; charset=utf-8", b"")
        assert request("/space%20name.png") == (200, "image/png", b"\x00\xff")
        assert request("/_drama/reader.css")[1].startswith("text/css")
        assert request("/missing")[0] == 404
        assert request("/", "POST")[0] == 405
        assert request("/book.toml")[0] == 404
        link = root / "out/site/link"
        link.symlink_to(config)
        for path in ("/link", "/.drama-files", "/../book.toml", "/%2e%2e%2fbook.toml"):
            assert request(path)[0] == 403, path
        link.unlink()
    finally:
        server.terminate()
        server.wait(timeout=8)
