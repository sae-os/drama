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
from urllib.error import HTTPError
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
        try:
            return request(session + "/execute/sync", {"script": script, "args": args})
        except HTTPError as error:
            raise AssertionError(json.load(error)["value"]["message"]) from error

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
                  if (arguments[1]) {
                    for (const term of ['ownership policy', 'pol own', 'polcy ownershp']) {
                      q.value=term; q.dispatchEvent(new w.Event('input'));
                      const marks=d.querySelectorAll('#results a:first-of-type mark');
                      if (marks.length!==2 || !!get('#results button')!==term.startsWith('polcy'))
                        throw Error(term);
                    }
                    get('#results button').click();
                    if (q.value!=='policy ownership') throw Error(q.value);
                  }
                  q.value=arguments[0]; q.dispatchEvent(new w.Event('input'));
                  const found=!!get('#results a');
                  q.value=''; q.dispatchEvent(new w.Event('input'));
                  const panel=get('#appearance');
                  if (panel) {
                    if (get('.page-rail')) get('.page-rail').open=true;
                    panel.open=true;
                    get('#appearance input[value=large]').click();
                  }
                  if (arguments[1]) {
                    const labels = [...d.querySelectorAll('[data-alert] > .alert')];
                    if (labels.length !== 7) throw Error('missing alerts');
                    const masks = labels.map(el=>w.getComputedStyle(el,'::before').maskImage);
                    if (new Set(masks).size !== 7 || masks.some(m=>!m.includes('data:image/svg+xml')))
                      throw Error('missing or duplicate callout icon');
                    const ctx = d.createElement('canvas').getContext('2d');
                    function luminance(color) {
                      ctx.fillStyle = color;
                      ctx.fillRect(0,0,1,1);
                      const [r,g,b] = Array.from(ctx.getImageData(0,0,1,1).data, byte=>{
                        const c=byte/255;
                        return c<=.04045 ? c/12.92 : ((c+.055)/1.055)**2.4;
                      });
                      return .2126*r + .7152*g + .0722*b + .05;
                    }
                    for (const mode of ['dark','black','light','system']) {
                      d.documentElement.dataset.palette=mode;
                      d.documentElement.style.setProperty('--accent','#ff00ff');
                      for (const el of labels) {
                        const ink=w.getComputedStyle(el).color;
                        const a=luminance(ink);
                        const b=luminance(w.getComputedStyle(el.parentNode).backgroundColor);
                        if (Math.max(a,b)/Math.min(a,b)<4.5 || ink==='rgb(255, 0, 255)')
                          throw Error(mode+' '+el.textContent+' contrast');
                      }
                    }
                  }
                  return [w.innerWidth,d.documentElement.scrollWidth<=d.documentElement.clientWidth,found,
                    w.performance.getEntriesByType('resource').every(r=>r.name.startsWith(location.origin+'/'))];
                """, "KCONFIG_SEED" if name == "consumer" else "needle", name != "consumer")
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
        (work / "src/introduction.md").write_text("# Needle\n\n## Policy and ownership files\n\n~~~sh\n" + "a"*200 + "\n~~~\n")
        with (work / "src/introduction.md").open("a") as chapter:
            for kind in ("NOTE", "WARNING", "TIP", "CAUTION", "DANGER", "IMPORTANT", "EXPERIMENTAL"):
                chapter.write(f"\n> [!{kind}]\n> Body\n")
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
