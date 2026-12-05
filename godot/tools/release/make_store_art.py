#!/usr/bin/env python3
"""Store listing art made from the game's own icon (tools/release/make_icon.py), so the listing and the launcher icon match (w138).
Writes into docs/store/art/ (not part of the game pack):
  icon_512.png          Google Play app icon: 512 x 512, opaque
  feature_1024x500.png  Google Play feature graphic: 1024 x 500, opaque, the symbol left and the title right
Usage: python3 -I tools/release/make_store_art.py [outdir]   (needs Pillow 10.1 or newer; deterministic)
Placeholders until an artist makes key art: keep the file names when they are replaced."""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ICONS = os.path.join(HERE, "..", "..", "assets", "icon")
TITLE = "QUANTUM TELEPORTAR"
TAG = "BE IN TWO PLACES AT ONCE"


def field(w, h):
    """The icon's violet field, stretched to a banner: bright behind the symbol, dark to the edges."""
    im = Image.new("RGB", (w, h))
    px = im.load()
    cx, cy = w * 0.25, h * 0.5
    for y in range(h):
        for x in range(w):
            t = min(1.0, math.hypot((x - cx) / (w * 0.62), (y - cy) / (h * 0.95)))
            px[x, y] = (int(40 * (1 - t) + 5 * t), int(14 * (1 - t) + 3 * t), int(88 * (1 - t) + 22 * t))
    return im


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "..", "docs", "store", "art")
    os.makedirs(out, exist_ok=True)
    full = Image.open(os.path.join(ICONS, "icon_1024.png")).convert("RGB")
    full.resize((512, 512), Image.LANCZOS).save(os.path.join(out, "icon_512.png"))

    w, h = 1024, 500
    im = field(w, h).convert("RGBA")
    fg = Image.open(os.path.join(ICONS, "icon_fg_432.png")).convert("RGBA").resize((520, 520), Image.LANCZOS)
    im.alpha_composite(fg, (int(w * 0.25) - 260, h // 2 - 260))
    title = ImageFont.load_default(size=58)
    tag = ImageFont.load_default(size=26)
    text = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(text)
    x = 462
    d.text((x, 176), "QUANTUM", font=title, fill=(255, 255, 255, 255))
    d.text((x, 244), "TELEPORTAR", font=title, fill=(120, 235, 255, 255))
    d.rectangle((x, 322, x + 150, 326), fill=(255, 120, 235, 255))
    d.text((x, 342), TAG, font=tag, fill=(255, 255, 255, 235))
    glow = text.filter(ImageFilter.GaussianBlur(9))
    im.alpha_composite(glow)
    im.alpha_composite(text)
    im.convert("RGB").save(os.path.join(out, "feature_1024x500.png"))
    print("store art written to", os.path.normpath(out))


main()
