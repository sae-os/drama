"""Embed local reader assets in the executable at build time."""
import os
from pathlib import Path

output = Path("core/generated/theme.ads")
output.parent.mkdir(exist_ok=True)
assets = os.environ.get("DRAMA_EXTENSIONS")
required = ("katex.min.js", "katex.min.css", "katex.LICENSE", "fonts/KaTeX_Main-Regular.woff2",
            "mermaid.min.js", "mermaid.LICENSE")
if not assets or not all((Path(assets) / name).is_file() for name in required):
    raise SystemExit("Missing reader assets. Run 'nix develop -c make preview' from the repository root.")
extensions = assets.replace('"', '""')
lines = ["package Theme is", f'   Extensions : constant String := "{extensions}";']
for name, suffix in (("CSS", "css"), ("JS", "js")):
    source = Path(f"theme/reader.{suffix}").read_text(encoding="ascii")
    if suffix == "js":
        source = source + "\n" + Path("theme/colors.js").read_text(encoding="ascii")
        source = source + "\n" + Path("theme/storage.js").read_text(encoding="ascii")
        source = source + "\n" + Path("theme/preferences.js").read_text(encoding="ascii")
        source = Path("theme/search.js").read_text(encoding="ascii") + "\n" + source
    lines.append(f"   {name} : constant String :=")
    for line in source.splitlines():
        lines.append('     "' + line.replace('"', '""') + '" & ASCII.LF &')
    lines.append('     "";')
lines.append("end Theme;")
text = "\n".join(lines) + "\n"
if not output.exists() or output.read_text() != text:
    output.write_text(text)
