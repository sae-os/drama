"""Render one static preview with the Nix-provided font and resvg."""
import base64
from pathlib import Path
import subprocess
import sys
import tempfile
import textwrap
import unicodedata
from xml.etree import ElementTree as ET


def render(svg):
    with tempfile.TemporaryDirectory() as empty:
        return subprocess.run(
            [renderer, "--resources-dir", empty, "--skip-system-fonts",
             "--use-font-file", font, "-", "-c"],
            input=svg, stdout=subprocess.PIPE, check=True, timeout=30, cwd=empty,
        ).stdout


def logo_data(path):
    data = Path(path).read_bytes()
    if path.lower().endswith(".svg"):
        # Permit embedded PNGs (including the SaeWiki mark), never file references.
        if b"<!" in data:
            raise ValueError("SVG declarations are unsupported")
        tree = ET.fromstring(data)
        for node in tree.iter():
            if node.tag.split("}")[-1] in ("style", "script", "foreignObject"):
                raise ValueError("use a simple SVG logo or PNG")
            for key, value in node.items():
                if key.split("}")[-1] in ("href", "src") and not value.startswith(
                    ("#", "data:image/png;base64,")
                ):
                    raise ValueError("external logo resource")
        tree.set("width", "128")
        tree.set("height", "128")
        data = render(ET.tostring(tree))
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("expected a PNG or SVG logo")
    return "data:image/png;base64," + base64.b64encode(data).decode("ascii")


def lines(value, width, count):
    # Reserve extra space for wide characters and long unbroken titles.
    value = " ".join(value.split())
    if any(unicodedata.east_asian_width(c) in ("W", "F") for c in value):
        width //= 2
    return textwrap.wrap(value, width, max_lines=count, placeholder="…")


def fit(value, size):
    # DejaVu Sans has wide glyphs such as W. Measure conservatively.
    units = sum(1 if unicodedata.east_asian_width(c) in ("W", "F")
                or c in "MW@%" else .79 for c in value)
    return min(size, int(990 / max(units, 1)))


def text(x, y, size, fill, value):
    ET.SubElement(canvas, "text", x=str(x), y=str(y), fill=fill,
                  **{"font-size": str(fit(value, size)), "font-family": "DejaVu Sans"}).text = value


if __name__ == "__main__":
    (_, renderer, font, out, book, title, description, bg, fg, accent, logo) = sys.argv
    canvas = ET.Element("svg", xmlns="http://www.w3.org/2000/svg", width="1200", height="630")
    ET.SubElement(canvas, "rect", width="1200", height="630", fill=bg)
    ET.SubElement(canvas, "rect", width="16", height="630", fill=accent)
    if logo != "-":
        ET.SubElement(canvas, "image", x="70", y="52", width="84", height="84",
                      href=logo_data(logo))
    text(176 if logo != "-" else 76, 107, 36, accent, "".join(lines(book, 29, 1)))
    for i, line in enumerate(lines(title, 20, 3)):
        text(76, 230 + i * 78, 65, fg, line)
    for i, line in enumerate(lines(description, 45, 2)):
        text(76, 493 + i * 44, 30, fg, line)
    Path(out).write_bytes(render(ET.tostring(canvas)))
