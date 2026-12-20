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
    (src / "missing.md").write_text("# Lost chapter\n")
    config.write_text(config.read_text() + '[errors]\nnot-found="missing.md"\n')
    (src / "space name.png").write_bytes(b"\x00\xff")
    server = subprocess.Popen(
        [cli, "serve", "--port", "0"], cwd=root, stdout=subprocess.PIPE, text=True
    )
    try:
        assert select.select([server.stdout], [], [], 12)[0], "preview startup timeout"
        line = server.stdout.readline().strip()
        assert line.startswith("DRAMA preview http://127.0.0.1:"), line
        port = int(line.rstrip("/").split(":")[-1])
        busy = subprocess.run([cli, "serve", "--port", str(port)], cwd=root,
                              capture_output=True, timeout=15)
        assert busy.returncode != 0 and busy.stderr
        assert b"Welcome to your book" in request("/")[2]
        assert request("/index.html?q=test", "HEAD") == (200, "text/html; charset=utf-8", b"")
        assert request("/space%20name.png") == (200, "image/png", b"\x00\xff")
        assert request("/_drama/reader.css")[1].startswith("text/css")
        status, mime, body = request("/deep/missing/page")
        assert status == 404 and mime.startswith("text/html")
        assert b"Lost chapter" in body and b'href="/_drama/reader.css"' in body
        assert request("/deep/missing/page", "HEAD") == (404, mime, b"")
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
            # Keep frames on the socket so select() can see queued reloads.
            stream = ws.makefile("rb", buffering=0)
            assert stream.readline().startswith(b"HTTP/1.1 101")
            headers = []
            while (line := stream.readline()) != b"\r\n":
                assert line
                headers.append(line)
            assert b"Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=\r\n" in headers

            def reload():
                frame = bytearray()
                while len(frame) < 8:
                    chunk = stream.read(8 - len(frame))
                    assert chunk, "preview closed the reload channel"
                    frame.extend(chunk)
                assert frame == b"\x81\x06reload", frame

            def quiet():
                assert not select.select([ws], [], [], 0.85)[0], "unexpected reload"

            quiet()
            chapter = src / "introduction.md"
            started = time.monotonic()
            for n in range(6):
                chapter.write_text(f"# Update {n}\n")
            elapsed = time.monotonic() - started

            # A paused writer can span multiple stable watcher samples.
            # Count every notification, then inspect the settled publication.
            reload()
            count = 1
            while select.select([ws], [], [], 0.85)[0]:
                reload()
                count += 1
                assert count <= 6, "reload loop after six saves"
            if elapsed < 0.2:  # one watcher polling interval
                assert count == 1, f"{count} reloads for a {elapsed:.3f}s burst"
            status, _, body = request("/")
            assert status == 200 and b"Update 5" in body, (
                f"{status=}, {count=}, {elapsed=:.3f}, page={body[-350:]!r}"
            )
            index = "/_drama/index.js"
            last_good = request(index)[2]
            assert b"update-5" in last_good and b"Welcome to your book" not in last_good
            chapter.write_bytes(b"# Broken \xff\n")
            quiet()
            assert request(index)[2] == last_good
            assert b"Update 5" in request("/")[2]
            chapter.write_text("# Repaired\n")
            reload()
            assert b"Repaired" in request("/")[2]
            chapter.write_text("# Update 5\n")
            reload()
            summary = src / "SUMMARY.md"
            original = summary.read_text()
            summary.write_text(original + "- [Broken](broken.md)\n")
            quiet()
            assert b"Update 5" in request("/")[2]
            assert request(index)[2] == last_good
            (src / "broken.md").write_text("# Recovered\n")
            reload()
            assert b"Recovered" in request("/broken.html")[2]
            assert b"broken.html" in request(index)[2]
            (src / "renamed.md").write_text("# Renamed heading\n")
            renamed_summary = summary.read_text().replace("broken.md", "renamed.md")
            summary.write_text(renamed_summary)
            reload()
            updated = request(index)[2]
            assert b"renamed-heading" in updated and b"broken.html" not in updated
            summary.write_text(original)
            reload()
            assert request(index)[2] == last_good
            config.write_text(config.read_text().replace("out/site", "alternate"))
            reload()
            assert (root / "alternate/index.html").exists()
            (src / "space name.png").write_bytes(b"updated")
            reload()
            assert request("/space%20name.png")[2] == b"updated"
            quiet()
            skin = root / "skin"
            skin.mkdir()
            css = skin / "theme.css"
            css.write_text("/* 1 */")
            base = config.read_text()
            config.write_text(base + '[theme]\ndirectory="skin"\n')
            reload()
            url = "/_drama/theme/theme.css"
            assert request(url)[2] == b"/* 1 */"
            css.write_text("/* 2 */")
            reload()
            assert request(url)[2] == b"/* 2 */"
            template = skin / "page.html"
            template.write_text("{{invalid}}")
            quiet()
            assert request(url)[2] == b"/* 2 */"
            template.unlink()
            reload()
            config.write_text(base)
            reload()
            assert request(url)[0] == 404
            config.write_text(base + '[reader]\nlayout="wiki"\n')
            reload()
            assert b"wiki-layout" in request("/")[2]
            config.write_text(base + '[reader]\nupdated="2025-02-29"\n')
            quiet()
            assert b"wiki-layout" in request("/")[2]
            config.write_text(base + '[reader]\nlayout="broken"\n')
            quiet()
            assert b"wiki-layout" in request("/")[2]
            config.write_text(base)
            reload()
            css.write_text("/* 3 */")
            quiet()
    finally:
        server.terminate()
        server.wait(timeout=8)
