"""Check the geometry of real card output without depending on exact glyph shapes."""
from pathlib import Path
import subprocess
import tempfile

from PIL import Image, ImageDraw


def draw(title, logo="-", *options):
    subprocess.run(["drama-card", "preview.png", "SaeWiki", title,
                    "Use an x86-64 Linux host with Git and Nix flakes enabled. "
                    "The first build needs network access for source repositories.",
                    "#161616", "#eeeeee", "#ff873d", logo, *options], cwd=root, check=True)
    with Image.open(root / "preview.png") as image:
        assert image.size == (1200, 630)
        # Only the heading and description have bright blue channels here.
        text = image.getchannel("B").point(lambda b: 255 if b > 140 else 0)
        box = text.crop((0, 155, 1200, 630)).getbbox()
        assert box and box[0] >= 60 and box[3] <= 390, box
        assert box[2] < (770 if logo == "mark.png" and not options else 1130), box
        return image.copy(), text


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    logo = Image.new("RGBA", (128, 128))
    ImageDraw.Draw(logo).ellipse((10, 10, 118, 118), fill="white")
    logo.save(root / "mark.png")
    logo.convert("RGB").save(root / "opaque.png")
    card, text = draw("Getting started", "mark.png")
    center = (980, 315)
    assert card.getpixel(center) == (57, 57, 57)
    tinted, _ = draw("Getting started", "mark.png", "accent", "32")
    assert tinted.getpixel(center)[0] > 90 > tinted.getpixel(center)[1]
    plain, _ = draw("Getting started", "mark.png", "off", "15")
    zero, _ = draw("Getting started", "mark.png", "original", "0")
    assert plain.tobytes() == zero.tobytes()
    assert plain.crop((0, 0, 200, 150)).tobytes() == card.crop((0, 0, 200, 150)).tobytes()
    # Detect a return to the fixed three-line title reservation.
    rows = text.crop((0, 155, 770, 540)).getprojection()[1]
    occupied = [i for i, value in enumerate(rows) if value]
    assert max(b - a for a, b in zip(occupied, occupied[1:])) < 80
    for name in ("-", "mark.png", "opaque.png"):
        draw("W" * 200, name)
        draw("An introduction to building and testing a kernel", name)
