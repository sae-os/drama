"""Drive a real Back navigation without Chromium's virtual clock."""
import json
from pathlib import Path
import subprocess
import sys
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
finally:
    try:
        if session:
            urlopen(Request(origin + session, method="DELETE"), timeout=5).close()
    finally:
        driver.terminate()
        driver.wait(timeout=5)
