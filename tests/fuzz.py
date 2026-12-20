"""Reproducible malformed-input and long-line smoke tests."""
import argparse
from pathlib import Path
import random
import subprocess
import tempfile
import time

from markdown import CLI, render

parser = argparse.ArgumentParser()
parser.add_argument("--seed", type=int, default=60219)
parser.add_argument("--cases", type=int, default=256)
args = parser.parse_args()
if args.cases < 1:
    parser.error("expected positive case count")
seed = args.seed
rng = random.Random(seed)
pieces = ["# ", "#", "<", ">", "*", "_", "`", "~", "\\", "|", "-", "[", "]",
          "(", ")", ":", " ", "\t", "λ", "雪", "🧭", "42. ", "!!", "&", "\n"]
with tempfile.TemporaryDirectory() as work:
    root = Path(work)
    subprocess.run([CLI, "init"], cwd=root, check=True)
    for n in range(args.cases):
        text = "".join(rng.choices(pieces, k=rng.randint(1, 600)))
        try:
            render(root, text)
        except Exception as exc:
            raise RuntimeError(f"seed {seed}, case {n}: {text!r}") from exc
    print(f"Malformed inputs: {args.cases} passed (seed {seed})")
    for marker in ["[", "<", "`", "_"]:
        text = marker * 32768
        start = time.monotonic()
        html = render(root, text)
        expected = {"<": "&lt;", "`": "<pre><code>", "_": "<hr>"}.get(marker, marker)
        assert expected in html
        print(f"32 KiB of {marker!r}: {time.monotonic() - start:.3f}s")
