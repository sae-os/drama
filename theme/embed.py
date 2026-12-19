"""Embed local reader assets in the executable at build time."""
import os
from pathlib import Path

output = Path("core/generated/theme.ads")
output.parent.mkdir(exist_ok=True)
extensions = os.environ.get("DRAMA_EXTENSIONS", "").replace('"', '""')
lines = ["package Theme is", f'   Extensions : constant String := "{extensions}";']
for name, suffix in (("CSS", "css"), ("JS", "js")):
    source = Path(f"theme/reader.{suffix}").read_text(encoding="ascii")
    lines.append(f"   {name} : constant String :=")
    for line in source.splitlines():
        lines.append('     "' + line.replace('"', '""') + '" & ASCII.LF &')
    lines.append('     "";')
lines.append("end Theme;")
text = "\n".join(lines) + "\n"
if not output.exists() or output.read_text() != text:
    output.write_text(text)
