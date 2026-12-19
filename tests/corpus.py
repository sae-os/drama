"""Compare published examples with DRAMA's chapter bodies. No example execution."""
from collections import Counter
import json
import os
from pathlib import Path
import re
import sys
import subprocess
import tempfile

from markdown import CLI, render


def cases(group):
    if group == "commonmark":
        for row in json.loads(Path(os.environ["COMMONMARK_SPEC"]).read_text()):
            yield row["section"], row["markdown"], row["html"]
    else:
        spec = Path(os.environ["GFM_SPEC"]).read_text().replace("→", "\t")
        for flag, source, expected in re.findall(
            r"^`{32} example([^\n]*)\n(.*?)^\.\n(.*?)^`{32}$", spec, re.M | re.S
        ):
            if flag.strip() != "disabled":
                yield flag.strip() or "base", source, expected


def normalize(html):
    # Ignore DRAMA heading IDs, equivalent entity spellings and cosmetic
    # inter-block breaks. Preserve code and inline whitespace.
    html = re.sub(r'(<h[1-6]) id="[^"]*"', r"\1", html.strip())
    html = re.sub(r"(<img [^>]+) />", r"\1>", html)
    html = re.sub(r"<(br|hr) />", r"<\1>", html)
    html = re.sub(r"(?<=\>)\n(?=</?(?:ul|ol|li|blockquote|p|h[1-6]|pre|hr|table|thead|tbody|tr|td|th)\b)", "", html)
    html = html.replace("<br>\n", "<br>")
    return re.sub(r"&#(?:x27|39);|&apos;", "'", html)


def compare(group):
    counts = Counter()
    failed = Counter()
    passed = set()
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        subprocess.run([CLI, "init"], cwd=root, check=True)
        for number, (section, source, expected) in enumerate(cases(group), 1):
            counts[section] += 1
            try:
                actual = render(root, source).split(">", 1)[1]
            except Exception as exc:
                raise RuntimeError(f"{group} example {number}: {source!r}") from exc
            if normalize(expected) != normalize(actual):
                failed[section] += 1
                if "--verbose" in sys.argv:
                    print(f"{number} {section}: {source!r} => {actual!r}, expected {expected!r}")
            else:
                passed.add(number)
    total = counts.total()
    assert total == {"commonmark": 652, "gfm": 670}[group], total
    print(f"{group} upstream examples: {total - failed.total()}/{total} normalized matches")
    for name, n in counts.items():
        print(f"  {name}: {n - failed[name]}/{n}")
    baseline = Path(__file__).with_name(group + ".baseline")
    if "--write-baseline" in sys.argv:
        baseline.write_text("".join(f"{i}\n" for i in sorted(passed)))
    else:
        expected = set(map(int, baseline.read_text().split()))
        assert expected <= passed, f"Regressed examples: {sorted(expected - passed)}"


if __name__ == "__main__":
    compare(sys.argv[1])
