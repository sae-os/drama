"""Render one static preview with the Nix-provided font and resvg."""
from io import BytesIO
from PIL import Image, ImageDraw, ImageFont, ImageColor, ImageOps
from pathlib import Path
import subprocess
import sys
import tempfile
from xml.etree import ElementTree as ET


def render(svg):
    with tempfile.TemporaryDirectory() as empty:
        return subprocess.run(
            [renderer, "--resources-dir", empty, "--skip-system-fonts",
             "--use-font-file", font, "-", "-c"],
            input=svg, stdout=subprocess.PIPE, check=True, timeout=30, cwd=empty,
        ).stdout


def read_logo(path):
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
        tree.set("width", "512")
        tree.set("height", "512")
        data = render(ET.tostring(tree))
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("expected a PNG or SVG logo")
    return Image.open(BytesIO(data)).convert("RGBA")


def wrap(value, face, width, limit):
    """Fit whole words, splitting only tokens wider than a line."""
    rest = " ".join(value.split())
    rows = []
    while rest and len(rows) < limit:
        low, high = 0, min(len(rest), 256)
        while low < high:
            mid = (low + high + 1) // 2
            if face.getlength(rest[:mid]) <= width:
                low = mid
            else:
                high = mid - 1
        stop = max(1, low)
        if stop < len(rest) and rest[stop] != " ":
            stop = max(0, rest.rfind(" ", 0, stop)) or stop
        rows.append(rest[:stop].rstrip())
        rest = rest[stop:].lstrip()
    if rest:
        while rows[-1] and face.getlength(rows[-1] + "…") > width:
            rows[-1] = rows[-1][:-1]
        rows[-1] = rows[-1].rstrip() + "…"
    return rows


def compose(book, title, description, bg, fg, accent, logo, mode="original", opacity=15):
    regular = Path(font)
    bold = regular.with_name("DejaVuSans-Bold.ttf")
    canvas = Image.new("RGB", (1200, 630), bg)
    pen = ImageDraw.Draw(canvas)
    mark = read_logo(logo) if logo != "-" else None

    def mix(color, amount):
        return tuple(round(a + (b - a) * amount)
                     for a, b in zip(ImageColor.getrgb(bg), ImageColor.getrgb(color)))

    # Fade the grid towards the text column.
    for x in range(610, 1200, 24):
        for y in range(16, 630, 24):
            pen.rectangle((x, y, x + 2, y + 2), fill=mix(accent, (x - 610) / 2000))
    pen.rectangle((0, 0, 12, 629), fill=accent)
    left = 76
    watermark = (mode != "off" and opacity > 0 and mark is not None
                 and mark.getchannel("A").getextrema()[0] == 0)
    if mark:
        if watermark:
            ghost = ImageOps.contain(mark, (400, 400))
            mask = ghost.getchannel("A").point(lambda alpha: alpha * opacity / 100)
            pixels = Image.new("RGB", ghost.size, accent) if mode == "accent" else ghost.convert("RGB")
            canvas.paste(pixels, (980 - ghost.width // 2, 315 - ghost.height // 2), mask)
        badge = ImageOps.contain(mark, (90, 90), Image.Resampling.LANCZOS)
        canvas.paste(badge, (left + 35 - badge.width // 2, 100 - badge.height // 2), badge)

    brand = ImageFont.truetype(bold, 35)
    label = wrap(book, brand, 640, 1)
    pen.text((left + 94 if mark else left, 100), "".join(label),
             font=brand, fill=accent, anchor="lm")
    width = 680 if watermark else 1030
    # Fit a short title on one line. Longer titles get two or three lines.
    for size in range(96, 51, -4):
        heading = ImageFont.truetype(bold, size)
        headings = wrap(title, heading, width, 3)
        if len(headings) == 1 or (size <= 72 and len(headings) == 2):
            break
    body = ImageFont.truetype(regular, 34)
    paragraphs = wrap(description, body, width, 3)
    step = round(size * 1.13)
    height = len(headings) * step + (32 + 48 * len(paragraphs) if paragraphs else 0)
    top = 350 - height // 2
    for line in headings:
        pen.text((left - 4, top + size), line, font=heading, fill=fg, anchor="ls")
        top += step
    for line in paragraphs:
        pen.text((left, top + 58), line, font=body, fill=mix(fg, .84), anchor="ls")
        top += 48
    pen.rectangle((left, 553, left + 85, 559), fill=accent)
    return canvas


if __name__ == "__main__":
    (_, renderer, font, out, book, title, description, bg, fg, accent, logo, *options) = sys.argv
    mode, opacity = options or ("original", "15")
    compose(book, title, description, bg, fg, accent, logo, mode, int(opacity)).save(out, format="PNG")
