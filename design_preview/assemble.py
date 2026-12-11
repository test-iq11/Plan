#!/usr/bin/env python3
from pathlib import Path
from base64 import b64encode
import json
import sys

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "flutter_app" / "assets"

def font(path):
    return b64encode((ASSETS / path).read_bytes()).decode()

def data(path):
    value = json.loads((ASSETS / path).read_text())
    return json.dumps(value, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")

template = (ROOT / "design_preview" / "index.html").read_text()
for marker, value in {
    "__FONT_REGULAR__": font("NotoSansArabic-Regular.ttf"),
    "__FONT_BOLD__": font("NotoSansArabic-Bold.ttf"),
    "__HERO_IMAGE__": font("preview-hero.webp"),
    "__CATALOG__": data("catalog.json"),
    "__DAILY_CONTENT__": data("daily_content.json"),
}.items():
    assert template.count(marker) == 1, marker
    template = template.replace(marker, value)
output = Path(sys.argv[1])
output.parent.mkdir(parents=True, exist_ok=True)
output.write_text(template)
print(f"Standalone preview is {output.stat().st_size:,} bytes")
