"""Optional local browser checks using WebDriver, no external Python packages."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
from threading import Thread
import time
from urllib.request import Request, urlopen

cli = Path("core/bin/drama").resolve()


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def end_headers(self):
        self.send_header("Content-Security-Policy",
                         "default-src 'self' data:; style-src 'self' 'unsafe-inline'")
        super().end_headers()


def exercise(browser, base, sites):
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    endpoint = f"http://127.0.0.1:{port}"

    def request(path, data=None, method=None):
        body = None if data is None else json.dumps(data).encode()
        req = Request(endpoint + path, body, {"Content-Type": "application/json"}, method=method)
        with urlopen(req, timeout=45) as response:
            if method != "DELETE":
                return json.load(response)["value"]

    def js(script, *args):
        return request(session + "/execute/sync", {"script": script, "args": args})

    if browser == "firefox":
        command = ["geckodriver", "--port", str(port)]
        options = {"moz:firefoxOptions": {"args": ["-headless"], "binary": shutil.which("firefox")}}
    else:
        command = ["chromedriver", f"--port={port}"]
        options = {"goog:chromeOptions": {"args": ["--headless", "--disable-background-networking"]}}
    driver = subprocess.Popen(command, stdout=subprocess.DEVNULL)
    session = None
    try:
        for _ in range(100):
            try:
                request("/status")
                break
            except OSError:
                time.sleep(.05)
        response = request("/session", {"capabilities": {"alwaysMatch": options}})
        session = "/session/" + response["sessionId"]
        print(browser, response["capabilities"]["browserVersion"], flush=True)
        request(session + "/url", {"url": base + "/frame.html"})
        for name in sites:
            for width in (360, 768, 1440):
                js("""let f=document.createElement('iframe');
                    f.width=arguments[0]; f.height=800; f.src=arguments[1];
                    document.body.replaceChildren(f)""", width, name + "/index.html")
                for _ in range(100):
                    if js("""const d=document.querySelector('iframe').contentDocument;
                        return d?.readyState==='complete' && !!d.querySelector('main')"""):
                        break
                    time.sleep(.05)
                result = js("""
                  const w=document.querySelector('iframe').contentWindow,d=w.document;
                  const get=s=>d.querySelector(s);
                  const q=get('#search input');
                  q.value=arguments[0]; q.dispatchEvent(new w.Event('input'));
                  const found=!!get('#results a');
                  q.value=''; q.dispatchEvent(new w.Event('input'));
                  const panel=get('#appearance');
                  if (panel) {
                    if (get('.page-rail')) get('.page-rail').open=true;
                    panel.open=true;
                    get('#appearance input[value=large]').click();
                  }
                  return [w.innerWidth,d.documentElement.scrollWidth<=d.documentElement.clientWidth,found,
                    w.performance.getEntriesByType('resource').every(r=>r.name.startsWith(location.origin+'/'))];
                """, "KCONFIG_SEED" if name == "consumer" else "needle")
                assert result == [width, True, True, True], (browser, name, width, result)
            print(name, "passed", flush=True)
    finally:
        try:
            if session:
                request(session, method="DELETE")
        finally:
            driver.terminate()
            driver.wait(timeout=10)


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    (root / "frame.html").write_text('<!doctype html><html><body></body></html>')
    sites = ["standard", "wiki", "theme"]
    for name in sites:
        work = root / (name + "-source")
        work.mkdir()
        subprocess.run([cli, "init"], cwd=work, check=True)
        (work / "src/introduction.md").write_text("# Needle\n\n~~~sh\n" + "a"*200 + "\n~~~\n")
        with (work / "book.toml").open("a") as config:
            if name == "wiki":
                config.write('\n[reader]\nlayout="wiki"\n')
            elif name == "theme":
                shutil.copytree("docs/field-theme", work / "skin")
                config.write('\n[theme]\ndirectory="skin"\n')
        subprocess.run([cli, "build"], cwd=work, check=True)
        (work / "book").rename(root / name)
    if os.getenv("DRAMA_WIKI_BOOK"):
        shutil.copytree(os.environ["DRAMA_WIKI_BOOK"], root / "consumer")
        sites.append("consumer")
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=tmp)) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            for browser in ("chromium", "firefox"):
                exercise(browser, f"http://127.0.0.1:{server.server_port}", sites)
        finally:
            server.shutdown()
