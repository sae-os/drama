"""Exercise the real CLI on an ephemeral loopback port."""
from http.client import HTTPConnection
from pathlib import Path
import os
import select
import socket
import time
import subprocess
import tempfile

cli = Path(os.environ.get("DRAMA_CLI", "core/bin/drama")).resolve()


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
        assert b"new WebSocket" in request("/_drama/reader.js")[2]
        assert b"WebSocket" not in (root / "out/site/_drama/reader.js").read_bytes()
        address = f"127.0.0.1:{port}"
        with socket.create_connection(("127.0.0.1", port), timeout=5) as ws:
            ws.sendall((
                f"GET /_drama/reload HTTP/1.1\r\nHost: {address}\r\n"
                f"Origin: http://{address}\r\nConnection: Upgrade\r\n"
                "Upgrade: websocket\r\nSec-WebSocket-Version: 13\r\n"
                "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n\r\n"
            ).encode())
            stream = ws.makefile("rb")
            assert stream.readline().startswith(b"HTTP/1.1 101")
            headers = []
            while (line := stream.readline()) != b"\r\n":
                assert line
                headers.append(line)
            assert b"Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=\r\n" in headers

            def reload():
                assert stream.read(8) == b"\x81\x06reload"

            def quiet():
                assert not select.select([ws], [], [], 0.85)[0], "unexpected reload"

            quiet()
            chapter = src / "introduction.md"
            for n in range(6):
                chapter.write_text(f"# Update {n}\n")
                time.sleep(0.02)
            reload()
            assert b"Update 5" in request("/")[2]
            quiet()
            summary = src / "SUMMARY.md"
            original = summary.read_text()
            summary.write_text(original + "- [Broken](broken.md)\n")
            quiet()
            assert b"Update 5" in request("/")[2]
            (src / "broken.md").write_text("# Recovered\n")
            reload()
            assert b"Recovered" in request("/broken.html")[2]
            config.write_text(config.read_text().replace("out/site", "alternate"))
            reload()
            assert (root / "alternate/index.html").exists()
            (src / "space name.png").write_bytes(b"updated")
            reload()
            assert request("/space%20name.png")[2] == b"updated"
            quiet()
    finally:
        server.terminate()
        server.wait(timeout=8)
