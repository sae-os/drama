"""Original regression cases. Report focused subsets separately from upstream specs."""
import argparse
from pathlib import Path
import subprocess
import tempfile

CLI = Path("core/bin/drama").resolve()
FIXTURE = Path(__file__).with_name("field-notes.md")
COMMON = [
    ("# Dawn", '<h1 id="dawn">Dawn</h1>'),
    ("**wind**", "<strong>wind</strong>"),
    ("`<wind>`", "<code>&lt;wind&gt;</code>"),
    ("> mist", "<blockquote><p>mist</p>"),
    ("- sun", "<ul><li>sun</li></ul>"),
    ("~~~\n&\n~~~", "<pre><code>&amp;\n</code></pre>"),
]
GFM = [
    ("|a|b|\n|---|---|\n|1|2|", "<td>1</td><td>2</td>"),
]
STRESS = [
    'id="sensor-readings"', 'href="#route"', "海風", "ضوء", "🧭",
    "# Sample only\n```python", "&lt;script&gt;alert(7)&lt;/script&gt;",
]
ABSENT = ['id="sample-only"', "<script>alert", 'data-id="private"']


def render(root, text):
    (root / "src/introduction.md").write_text(text)
    subprocess.run([CLI, "build"], cwd=root, check=True, timeout=10)
    return (root / "book/index.html").read_text().split('<main ', 1)[1].split('</main>')[0]


def run(group):
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        subprocess.run([CLI, "init"], cwd=root, check=True)
        if group == "stress":
            html = render(root, FIXTURE.read_text())
            for expected in STRESS:
                assert expected in html, expected
            for unexpected in ABSENT:
                assert unexpected not in html, unexpected
            print(f"Stress fixture: {len(STRESS) + len(ABSENT)} assertions passed")
        else:
            cases = COMMON if group == "commonmark" else GFM
            for source, expected in cases:
                html = render(root, source)
                assert expected in html, (source, expected, html)
            print(f"{group} regression subset: {len(cases)}/{len(cases)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("group", choices=["commonmark", "gfm", "stress"])
    run(parser.parse_args().group)
