#!/usr/bin/env python3
"""w135-vehicles: the tiling detail maps of the roster craft (tanks, aircraft, helicopters, bikes, boats): own-made, procedural, no third-party art.
One tile = 2 m of hull (CraftLookW135 maps it triplanar in object space): irregular plate seams, rivet rows along them, access hatches, a fine rolled-steel grain.
  python3 tools/textures/make_w135_craft.py      -> assets/textures/craft_panel_normal.png (OpenGL +Y), craft_panel_rough.png (grey = roughness offset, 128 = none)
Deterministic (fixed seed)."""
import os
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(13502)
h = np.zeros((N, N), dtype=np.float64)
yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)


def seam_x(x0, y0, y1, w=2.2, depth=1.0):
    d = np.abs(((xx - x0 + N / 2) % N) - N / 2)
    m = (yy >= y0) & (yy < y1) if y1 > y0 else ((yy >= y0) | (yy < y1))
    return np.where(m, np.exp(-(d / w) ** 2) * depth, 0.0)


def seam_y(y0, x0, x1, w=2.2, depth=1.0):
    d = np.abs(((yy - y0 + N / 2) % N) - N / 2)
    m = (xx >= x0) & (xx < x1) if x1 > x0 else ((xx >= x0) | (xx < x1))
    return np.where(m, np.exp(-(d / w) ** 2) * depth, 0.0)


seams = np.zeros_like(h)
rivets = np.zeros_like(h)
# rows of plates (horizontal seams through the whole tile), staggered vertical seams per row
rows = [0, 118, 260, 384]
for ri, y0 in enumerate(rows):
    y1 = rows[(ri + 1) % len(rows)]
    seams = np.maximum(seams, seam_y(y0, 0, N))
    xs = np.sort(rng.choice(np.arange(20, N - 20, 4), size=3, replace=False)) + (ri * 61) % 97
    for x0 in xs % N:
        seams = np.maximum(seams, seam_x(x0, y0, y1))
        # a rivet line beside the seam
        ys = np.arange(y0 + 10, (y1 if y1 > y0 else y1 + N) - 6, 16) % N
        for ry in ys:
            for off in (-7, 7):
                d2 = ((xx - (x0 + off)) % N - 0) ** 2
                dx = np.minimum(np.abs(xx - ((x0 + off) % N)), N - np.abs(xx - ((x0 + off) % N)))
                dy = np.minimum(np.abs(yy - ry), N - np.abs(yy - ry))
                rivets = np.maximum(rivets, np.clip(1.0 - (dx * dx + dy * dy) / 6.0, 0.0, 1.0))
# two access hatches with rounded corners
for cx, cy, w2, h2 in ((150, 190, 46, 30), (400, 60, 34, 34)):
    dx = np.abs(xx - cx) - w2
    dy = np.abs(yy - cy) - h2
    dd = np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2) + np.minimum(np.maximum(dx, dy), 0) - 4.0
    seams = np.maximum(seams, np.exp(-(dd / 1.8) ** 2))
# fine grain: blurred noise stretched along x (rolled plate)
g = rng.standard_normal((N, N))
for _ in range(3):
    g = (g + np.roll(g, 1, 1) + np.roll(g, -1, 1) + np.roll(g, 2, 1) + np.roll(g, -2, 1)) / 5.0
g = (g + np.roll(g, 1, 0) + np.roll(g, -1, 0)) / 3.0
h = -1.6 * seams + 1.3 * rivets + 0.18 * g
# normal from height (wrap), OpenGL convention (+Y up)
k = 2.2
dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
nx, ny, nz = -dx, dy, np.ones_like(h)
ln = np.sqrt(nx * nx + ny * ny + nz * nz)
nrm = np.stack([nx / ln, ny / ln, nz / ln], -1)
img = ((nrm * 0.5 + 0.5) * 255.0 + 0.5).clip(0, 255).astype(np.uint8)
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures")
Image.fromarray(img, "RGB").save(os.path.join(root, "craft_panel_normal.png"), optimize=True)
# roughness: seams and rivet heads a little rougher (grime), plates a soft mottled variation
mot = rng.standard_normal((N // 16, N // 16))
mot = np.kron(mot, np.ones((16, 16)))
for _ in range(6):
    mot = (mot + np.roll(mot, 3, 0) + np.roll(mot, -3, 0) + np.roll(mot, 3, 1) + np.roll(mot, -3, 1)) / 5.0
r = 128 + 70 * seams + 30 * rivets + 22 * mot / (np.abs(mot).max() + 1e-6) + 10 * g
Image.fromarray(r.clip(0, 255).astype(np.uint8), "L").save(os.path.join(root, "craft_panel_rough.png"), optimize=True)
print("craft_panel_normal.png, craft_panel_rough.png", N)

# camouflage (armour) and mottled grime (other craft): greyscale multiply maps for the material's detail layer, 2 tiles per 4 m (tileable: built from wrapped noise)
def blobs(scale, seed, octaves=3):
    r = np.random.default_rng(seed)
    out = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        n = max(4, N // (scale >> o))
        g = r.standard_normal((n, n))
        f = np.fft.fft2(g)
        big = np.zeros((N, N), dtype=complex)
        h2 = n // 2
        big[:h2, :h2] = f[:h2, :h2]
        big[:h2, -h2:] = f[:h2, -h2:]
        big[-h2:, :h2] = f[-h2:, :h2]
        big[-h2:, -h2:] = f[-h2:, -h2:]
        out += amp * np.real(np.fft.ifft2(big))
        amp *= 0.45
    return (out - out.mean()) / (out.std() + 1e-9)


a = blobs(160, 7, 2)
b = blobs(128, 8, 2)
camo = np.full((N, N), 1.0)
camo = np.where(a > 0.35, 0.62, camo)
camo = np.where((b > 0.55) & (a <= 0.35), 0.80, camo)
camo = camo * (1.0 + 0.015 * g)
Image.fromarray((camo * 255).clip(0, 255).astype(np.uint8), "L").save(os.path.join(root, "craft_camo.png"), optimize=True)
grime = 0.93 + 0.07 * np.tanh(blobs(128, 9, 3)) - 0.25 * seams
Image.fromarray((grime * 255).clip(0, 255).astype(np.uint8), "L").save(os.path.join(root, "craft_grime.png"), optimize=True)
print("craft_camo.png, craft_grime.png (detail multiply, 255 = x1)")
