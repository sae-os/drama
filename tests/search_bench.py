"""Local benchmark. Pass a DRAMA binary to compare another checkout."""
import gzip
import json
from pathlib import Path
import platform
import subprocess
import sys
import tempfile
import time

binary = Path(sys.argv[1] if len(sys.argv) > 1 else "core/bin/drama").resolve()
print(platform.platform(), subprocess.check_output(["chromium", "--version"], text=True))
for size in (100, 1000):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        subprocess.run([binary, "init"], cwd=root, check=True)
        src = root / "src"
        summary = []
        for i in range(size):
            summary.append(f"- [Chapter {i}](p{i}.md)\n")
            (src / f"p{i}.md").write_text(
                f"# Field notes {i}\n\nCafé 東京 🌍\n\n" +
                ("## Usage\n\nRead the workspace guide.\n\n~~~\nmess sync --locked\n~~~\n\n" * 3)
                + f"Lookup token-{i:05d}\n")
        (src / "SUMMARY.md").write_text("".join(summary))
        start = time.monotonic()
        subprocess.run([binary, "build"], cwd=root, check=True)
        elapsed = time.monotonic() - start
        book = root / "book"
        data = (book / "_drama/index.js").read_bytes()
        print(size, "chapters, build seconds", round(elapsed, 3),
              "index bytes", len(data), "gzip", len(gzip.compress(data)), flush=True)
        script = """
<script>
addEventListener('DOMContentLoaded', () => {
  const input = document.querySelector('#search input');
  const stats = {setup: performance.now()};
  for (const q of ['workspace', 'token-00042', 'unmatched-query']) {
    const times = [];
    for (let i=0; i<23; i++) {
      const start = performance.now();
      input.value = q;
      input.dispatchEvent(new Event('input'));
      void document.body.offsetHeight;
      if (i>=3) times.push(performance.now()-start);
    }
    times.sort((a,b)=>a-b);
    stats[q] = [times[9], times[18]];
  }
  document.body.textContent = JSON.stringify(stats);
});
</script>"""
        (book / "bench.html").write_text((book / "index.html").read_text() + script)
        for run in range(3):
            dom = subprocess.check_output(["chromium", "--headless", "--no-first-run",
                "--disable-background-networking", f"--user-data-dir={root}/profile{run}",
                "--dump-dom", (book / "bench.html").as_uri()], text=True, timeout=90)
            result = json.loads(dom.split("<body>")[1].split("</body>")[0])
            print(json.dumps(result), flush=True)
