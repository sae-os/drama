"""Local Linux benchmark. JSON lines on stdout, no CI timing thresholds."""
import argparse
import gzip
import json
import os
from pathlib import Path
import platform
import select
import shutil
import subprocess
import tempfile
import time
from urllib.request import urlopen

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("binary", nargs="?", type=Path, default=Path("core/bin/drama"))
parser.add_argument("--sizes", nargs="+", type=int, default=[100, 1000])
parser.add_argument("--runs", type=int, default=3)
parser.add_argument("--timeout", type=int, default=600)
parser.add_argument("--preview", action="store_true")
args = parser.parse_args()
binary = args.binary.resolve()
if min(args.runs, args.timeout) < 1 or min(args.sizes) < 2 or max(args.sizes) > 10000:
    parser.error("positive values required, 2 to 10000 chapters")


def timed(command):
    start = time.monotonic()
    with subprocess.Popen([binary, command], cwd=root) as child:
        while True:
            pid, status, usage = os.wait4(child.pid, os.WNOHANG)
            if pid:
                child.returncode = os.waitstatus_to_exitcode(status)
                if child.returncode:
                    raise subprocess.CalledProcessError(child.returncode, child.args)
                return [round(time.monotonic() - start, 4), usage.ru_maxrss]
            if time.monotonic() - start > args.timeout:
                child.kill()
                raise TimeoutError(command)
            time.sleep(.002)


def reload_time():
    server = subprocess.Popen([binary, "serve", "--port", "0"], cwd=root,
                              stdout=subprocess.PIPE, text=True, start_new_session=True)
    try:
        assert select.select([server.stdout], [], [], args.timeout)[0]
        url = server.stdout.readline().split()[-1]
        assert url.startswith("http://127.0.0.1:")
        start = time.monotonic()
        with (src / "p0.md").open("a") as chapter:
            chapter.write("\n\nPreview sentinel\n")
        while time.monotonic() - start < args.timeout:
            with urlopen(url, timeout=5) as response:
                if b"Preview sentinel" in response.read():
                    return round(time.monotonic() - start, 4)
            time.sleep(.1)
        raise TimeoutError("reload")
    finally:
        server.terminate()
        try:
            server.wait(timeout=10)
        except subprocess.TimeoutExpired:
            server.kill()
            server.wait()


def browser():
    script = """
<script>
addEventListener('DOMContentLoaded', () => {
  const input = document.querySelector('#search input');
  const stats = {setup: performance.now()};
  for (const q of ['workspace', 'workspcae', 'read guide', 'guide read', 'rea gui', 'workspce guide', 'TOKEN', 'unmatched-query']) {
    const times = [];
    for (let i=0; i<23; i++) {
      const start = performance.now();
      input.value = q;
      input.dispatchEvent(new Event('input'));
      void document.body.offsetHeight;
      if (i>=3) times.push(performance.now()-start);
    }
    const link = document.querySelector('#results a');
    if (Boolean(link) !== (q !== 'unmatched-query') ||
        (q === 'TOKEN' && !link.pathname.endsWith('/PAGE.html'))) throw Error(q);
    times.sort((a,b)=>a-b);
    stats[q] = [times[9], times[18]];
  }
  document.body.textContent = JSON.stringify(stats);
});
</script>"""
    target = min(42, size - 1)
    script = script.replace("TOKEN", f"token-{target:05d}").replace("PAGE", f"p{target}")
    probe = book / "bench.html"
    probe.write_text((book / "index.html").read_text() + script)
    dom = subprocess.check_output(["chromium", "--headless", "--no-first-run",
        "--disable-background-networking", f"--user-data-dir={root}/profile",
        "--dump-dom", probe.as_uri()], text=True, timeout=args.timeout)
    probe.unlink()
    return json.loads(dom.split("<body>")[1].split("</body>")[0])


print(json.dumps(dict(host=platform.platform(), binary=str(binary),
                      browser=subprocess.check_output(["chromium", "--version"], text=True).strip())))
for size in args.sizes:
    for run in range(1 if size == 10000 else args.runs + 1):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            if shutil.disk_usage(root).free < 160 * size**2 + 512 * 1024**2:
                raise RuntimeError("insufficient space for two publication trees, choose another TMPDIR")
            subprocess.run([binary, "init"], cwd=root, check=True, timeout=15)
            src, book = root / "src", root / "book"
            summary = []
            for i in range(size):
                summary.append(f"- [Chapter {i}](p{i}.md)\n")
                (src / f"p{i}.md").write_text(
                    f"# Field notes {i}\n\nCafé 東京 🌍\n\n[Next](p{(i+1)%size}.md)\n\n" +
                    ("## Usage\n\nRead the workspace guide.\n\n~~~\nmess sync --locked\n~~~\n\n" * 3)
                    + f"Lookup token-{i:05d}\n")
            (src / "SUMMARY.md").write_text("".join(summary))
            row = dict(size=size, run=run, warmup=(size != 10000 and not run))
            for phase, command in [('check', 'check'), ('clean', 'build'), ('repeat', 'build')]:
                row[phase] = timed(command)
                print(json.dumps(row), flush=True)
            assert len(list(book.glob("*.html"))) == size + 1
            data = (book / "_drama/index.js").read_bytes()
            row.update(index=len(data), gzip=len(gzip.compress(data)),
                       output=sum(p.stat().st_size for p in book.rglob("*") if p.is_file()))
            row["browser"] = browser()
            if args.preview:
                row["reload"] = reload_time()
            print(json.dumps(row), flush=True)
