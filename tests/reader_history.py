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
    follow(url)
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setEmulatedMedia", "params": {"media": "print"}})
    assert request(session + "/execute/sync", {
        "script": """return matchMedia("print").matches &&
          ["figcaption", ".alert", ".section-number", ".source-metadata"].every(
            s => document.querySelector(s).getClientRects().length > 0);""", "args": []})
    request(session + "/goog/cdp/execute", {
        "cmd": "Emulation.setEmulatedMedia", "params": {"media": "screen"}})
    site = tempfile.TemporaryDirectory()
    shutil.copytree(Path.cwd().parent, Path(site.name) / "themed")
    handler = partial(SimpleHTTPRequestHandler, directory=site.name)
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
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
