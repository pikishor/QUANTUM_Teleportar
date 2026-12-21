#!/usr/bin/env python3
"""Store listing art made from the game's own icon (tools/release/make_icon.py), so the listing and the launcher icon match (w138).
Writes into docs/store/art/ (not part of the game pack):
  icon_512.png          Google Play app icon: 512 x 512, opaque
  feature_1024x500.png  Google Play feature graphic: 1024 x 500, opaque, the symbol left and the title right
Usage: python3 -I tools/release/make_store_art.py [outdir]   (needs Pillow 10.1 or newer; deterministic)
Placeholders until an artist makes key art: keep the file names when they are replaced.

Wave 146: when docs/store/art/keyframe_1920x1080.png is there (a REAL frame of the game, HUD off, written by tools/release/store_shots_w146.sh), the feature graphic is made
from that frame instead of the flat violet field: the frame fills the banner, a dark violet veil on the left carries the symbol and the title. Also written then:
  icon_1024.png         App Store icon: 1024 x 1024, opaque (the game's own launcher icon)
  feature_frame.txt     which frame the banner was made from"""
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


def frame_banner(frame, w, h):
    """A real game frame as the banner: scaled to cover, the upper part of the frame kept (the skyline), a violet veil from the left for the symbol and the title."""
    fw, fh = frame.size
    k = max(w / fw, h / fh)
    big = frame.resize((int(round(fw * k)), int(round(fh * k))), Image.LANCZOS)
    left = (big.size[0] - w) // 2
    top = int((big.size[1] - h) * 0.3)
    im = big.crop((left, top, left + w, top + h)).convert("RGBA")
    veil = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = veil.load()
    for x in range(w):
        t = max(0.0, 1.0 - x / (w * 0.86))
        a = int(235 * t ** 0.8)
        for y in range(h):
            px[x, y] = (16, 5, 40, a)
    im.alpha_composite(veil)
    return im


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "..", "docs", "store", "art")
    os.makedirs(out, exist_ok=True)
    full = Image.open(os.path.join(ICONS, "icon_1024.png")).convert("RGB")
    full.resize((512, 512), Image.LANCZOS).save(os.path.join(out, "icon_512.png"))

    w, h = 1024, 500
    key = os.path.join(out, "keyframe_1920x1080.png")
    if os.path.isfile(key):
        full.save(os.path.join(out, "icon_1024.png"))
        im = frame_banner(Image.open(key).convert("RGB"), w, h)
        fg = Image.open(os.path.join(ICONS, "icon_fg_432.png")).convert("RGBA").resize((400, 400), Image.LANCZOS)
        im.alpha_composite(fg, (int(w * 0.17) - 200, h // 2 - 200))
        with open(os.path.join(out, "feature_frame.txt"), "w") as f:
            f.write("feature_1024x500.png is made from keyframe_1920x1080.png, a real frame of the game (HUD off) rendered by godot/tools/release/store_shots_w146.sh.\n")
        tx = 372
    else:
        im = field(w, h).convert("RGBA")
        fg = Image.open(os.path.join(ICONS, "icon_fg_432.png")).convert("RGBA").resize((520, 520), Image.LANCZOS)
        im.alpha_composite(fg, (int(w * 0.25) - 260, h // 2 - 260))
        tx = 462
    title = ImageFont.load_default(size=58)
    tag = ImageFont.load_default(size=26)
    text = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(text)
    x = tx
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
