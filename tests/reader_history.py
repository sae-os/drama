"""Drive a real Back navigation without Chromium's virtual clock."""
import json
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from pathlib import Path
import subprocess
import sys
import tempfile
import shutil
import time
from urllib.request import Request, urlopen


def request(path, data=None):
    body = json.dumps(data).encode() if data is not None else None
    req = Request(origin + path, body, {"Content-Type": "application/json"})
    with urlopen(req, timeout=10) as response:
        return json.load(response)["value"]


def execute(script):
    return request(session + "/execute/sync", {"script": script, "args": []})


def preferences(base):
    request(session + "/url", {"url": base + "/themed/sub/chapter.html"})
    execute("""
      document.querySelector('.page-rail').open = true;
      document.querySelector('#appearance summary').focus();
    """)
    request(session + "/actions", {"actions": [{
        "type": "key", "id": "keyboard",
        "actions": [{"type": op, "value": key} for key in ("\ue007", "\ue004")
                    for op in ("keyDown", "keyUp")]}]})
    assert execute("""return document.activeElement.name === 'palette' &&
      getComputedStyle(document.activeElement).outlineStyle !== 'none'""")
    execute("""document.querySelector('#appearance input[value=black]').click()""")
    for path, expected in [("/themed/index.html", "black"), ("/other/index.html", "system"),
                           ("/themed/introduction.html", "black")]:
        request(session + "/url", {"url": base + path})
        assert execute("return document.documentElement.dataset.palette") == expected
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setEmulatedMedia", "params": {"features": [
            {"name": "prefers-reduced-motion", "value": "reduce"}]}})
    # A 1280px window at 200% browser zoom has a 640 CSS pixel viewport.
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setDeviceMetricsOverride", "params": {
            "width": 640, "height": 400, "deviceScaleFactor": 2, "mobile": False}})
    assert execute("""
        document.querySelector('.page-rail').open = true;
        document.querySelector('#appearance').open = true;
        return matchMedia('(prefers-reduced-motion: reduce)').matches &&
          innerWidth === 640 && devicePixelRatio === 2 &&
          document.documentElement.scrollWidth <= innerWidth""")
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setEmulatedMedia", "params": {"features": [
            {"name": "forced-colors", "value": "active"}]}})
    assert execute("""const input = document.querySelector('#search input');
        input.focus();
        return matchMedia('(forced-colors: active)').matches &&
          getComputedStyle(input).outlineStyle !== 'none' &&
          getComputedStyle(input).color !== getComputedStyle(input).backgroundColor""")
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setEmulatedMedia", "params": {"features": []}})
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.clearDeviceMetricsOverride", "params": {}})


def active(expected):
    for _ in range(50):
        value = request(session + "/execute/sync", {
            "script": "return document.querySelector('.outline [aria-current]')?.hash",
            "args": [],
        })
        if value == expected:
            return
        time.sleep(0.05)
    raise AssertionError((expected, value))


def follow(base):
    request(session + "/url", {"url": base})
    def keys(value):
        request(session + "/actions", {"actions": [{
            "type": "key", "id": "keyboard",
            "actions": [{"type": op, "value": key}
                        for key in value for op in ("keyDown", "keyUp")]}]})

    keys("/getpgrp()")
    keys("\ue015\ue015\ue007")  # Down, Down, Enter
    active("#lookup-2")
    assert request(session + "/url") == base + "#lookup-2"
    keys("/beacon observations\ue007")
    for _ in range(60):
        if request(session + "/url").endswith("/introduction.html#beacon-observations"):
            break
        time.sleep(0.05)
    else:
        raise AssertionError("search did not reach the first chapter")


driver = subprocess.Popen(["chromedriver", "--port=0"], stdout=subprocess.PIPE, text=True)
session = None
try:
    for line in driver.stdout:
        if "started successfully on port" in line:
            origin = "http://127.0.0.1:" + line.split()[-1].rstrip(".")
            break
    options = {"goog:chromeOptions": {"args": ["--headless", "--disable-background-networking"]}}
    session = "/session/" + request("/session", {"capabilities": {
        "alwaysMatch": options}})["sessionId"]
    url = Path(sys.argv[1]).resolve().as_uri()
    request(session + "/url", {"url": url + "#second"})
    active("#second")
    request(session + "/url", {"url": url + "#details"})
    active("#details")
    request(session + "/back", {})
    active("#second")
    # A short tail leaves several headings below the activation line.
    short = Path("short.html").resolve().as_uri()
    request(session + "/url", {"url": short})
    active("#one")
    execute("window.scrollTo(0,document.documentElement.scrollHeight)")
    active("#five")
    execute("window.scrollTo(0,0)")
    active("#one")
    # Several terminal fragments share one physical scroll position.
    for fragment in ("#lookup-12", "#details"):
        request(session + "/url", {"url": url + fragment})
        active(fragment)
    request(session + "/back", {})
    active("#lookup-12")
    request(session + "/forward", {})
    active("#details")
    execute("window.scrollTo(0,0)")
    active("#second")
    execute("""const rail = document.querySelector('.page-rail');
      rail.open = true;
      rail.style.maxHeight = '150px';
      window.scrollTo(0,document.documentElement.scrollHeight)""")
    active("#details")
    assert execute("""const rail = document.querySelector('.page-rail');
      const item = rail.querySelector('[aria-current]').getBoundingClientRect();
      return rail.scrollTop > 0 && item.bottom <= rail.getBoundingClientRect().bottom + 1 &&
        document.querySelectorAll('.outline [aria-current]').length === 1 &&
        scrollY + innerHeight >= document.documentElement.scrollHeight - 1""")
    execute("document.querySelector('.page-rail').style.maxHeight = ''; window.scrollTo(0,0)")
    active("#second")
    # The page has no scroll range when only a few headings remain.
    execute("""document.querySelector('main').style.cssText='height:100px;overflow:hidden';
      document.querySelector('.page-rail').open=false;
      document.querySelector('.chapters-rail').open=false;""")
    active("#second")
    request(session + "/refresh", {})
    follow(url)
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setEmulatedMedia", "params": {"media": "print"}})
    assert execute("return getComputedStyle(document.querySelector('#appearance')).display === 'none'")
    assert request(session + "/execute/sync", {
        "script": """return matchMedia("print").matches &&
          ["figcaption", ".alert", ".section-number", ".source-metadata"].every(
            s => document.querySelector(s).getClientRects().length > 0);""", "args": []})
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setEmulatedMedia", "params": {"media": "screen"}})
    site = tempfile.TemporaryDirectory()
    shutil.copytree(Path.cwd().parent, Path(site.name) / "themed")
    shutil.copytree(Path.cwd().parent, Path(site.name) / "other")
    handler = partial(SimpleHTTPRequestHandler, directory=site.name)
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            preferences(f"http://127.0.0.1:{server.server_port}")
            follow(f"http://127.0.0.1:{server.server_port}/themed/sub/chapter.html")
        finally:
            server.shutdown()
            site.cleanup()
finally:
    try:
        if session:
            urlopen(Request(origin + session, method="DELETE"), timeout=5).close()
    finally:
        driver.terminate()
        driver.wait(timeout=5)
