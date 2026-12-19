"""Original regression cases. Report focused subsets separately from upstream specs."""
import argparse
from pathlib import Path
import subprocess
import tempfile

CLI = Path("core/bin/drama").resolve()
FIXTURE = Path(__file__).with_name("field-notes.md")
COMMON = [
    ("    north\n    south", "<pre><code>north\nsouth\n</code></pre>"),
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
STRESS += ['CO<sub>2</sub>', 'r<sup>3</sup>', '<kbd>Esc</kbd>', '<mark>flag</mark>',
           '<details><summary>Open log</summary>', 'Line<br>break and <code>&lt;br&gt;</code>',
           r'<span class="math">\sqrt{x^2+y^2}</span>', '<div class="math display">',
           '<pre class="diagram"><code>flowchart LR']
STRESS += ['class="alert">WARNING', 'href="#fn-tide"', '<aside id="fn-tide">',
           '<p>Record the time.</p>', '<dl><dt>Bearing</dt><dd>A compass direction.</dd>']
ABSENT += ["draft: false", "Weather log", "[!NOTE]"]
GFM += [
    (r"~~**log**~~", "<del><strong>log</strong></del>"),
    ("- [X] map", 'type="checkbox" disabled checked'),
    ("https://example.org.", 'href="https://example.org">https://example.org</a>.'),
    ("<a@example.org>", 'href="mailto:a@example.org"'),
    ("|a|b|\n|:-:|-:|\n|`p\\|q`|5|", 'text-align:center"><code>p|q</code>'),
]
STRESS += ['<code>v | w</code>', '<del><strong>Old chart</strong>', 'disabled checked',
           'text-align:right">81', 'href="mailto:log@example.org"']
COMMON += [
    ("Wind\n----", '<h2 id="wind">Wind</h2>'),
    ("* * *", "<hr>"),
    ("42. east\n1. west", '<ol start="42"><li>east</li><li>west'),
    ("> ~~~\n> code\n> ~~~", "<blockquote><pre><code>code\n</code></pre>"),
    ("- top\n\n  more\n\n  ~~~\n  sample\n  ~~~", "<li>top<p>more</p>\n<pre><code>sample"),
]
STRESS += ['<ol start="42">', '<h2 id="harbour-index">Harbour index</h2>', '<hr>']
COMMON += [
    ("***warm***", "<em><strong>warm</strong></em>"),
    ("__map *key*__", "<strong>map <em>key</em></strong>"),
    ("a_b_c", "<p>a_b_c</p>"),
    ("`` `sea` ``", "<code>`sea`</code>"),
    (r"\*no\*", "<p>*no*</p>"),
    ("A  \nB\\\nC", "A<br>B<br>C"),
    ("[one][x]\n\n[x]: https://example.org", 'href="https://example.org">one</a>'),
]
STRESS += ["<em><strong>flashlight</strong></em>", "sensor_bus_id", "Dawn<br>Dusk",
           'href="https://example.org/radio">radio</a>']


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
            subprocess.run([CLI, "check"], cwd=root, check=True)
            for asset in ("katex.min.css", "mermaid.min.js", "katex.min.js"):
                assert (root / "book/_drama" / asset).is_file()
            assert "keep: this" in render(root, "---\nkeep: this\n# No closing fence")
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
