"""Wave 135 (w135-enemies): two tiling DETAIL NORMAL MAPS for the rebuilt roster bodies (assets/shaders/foe_creature_w135.gdshader), own-made from noise, no source images.
  assets/textures/foe_w135_detail_hard.png   hard surfaces: panel seams on an irregular grid, rivets along the seams, fine brushed scratches, a little pitting
  assets/textures/foe_w135_detail_skin.png   organic: overlapping cellular scales with pores
512 x 512, OpenGL convention (+Y up), tiling. Run: python3 tools/blender/make_w135_detail.py   (numpy, Pillow)"""
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures"))
rng = np.random.default_rng(135)
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)


def blur(h, r):
    k = np.exp(-0.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2)
    k /= k.sum()
    for ax in (0, 1):
        h = sum(np.roll(h, i - 3 * r, axis=ax) * k[i] for i in range(len(k)))
    return h


def value_noise(cells):
    g = rng.random((cells, cells)).astype(np.float32)
    u = xx / N * cells
    v = yy / N * cells
    i0 = np.floor(u).astype(int) % cells
    j0 = np.floor(v).astype(int) % cells
    fu = u - np.floor(u)
    fv = v - np.floor(v)
    fu = fu * fu * (3 - 2 * fu)
    fv = fv * fv * (3 - 2 * fv)
    a = g[j0, i0]
    b = g[j0, (i0 + 1) % cells]
    c = g[(j0 + 1) % cells, i0]
    d = g[(j0 + 1) % cells, (i0 + 1) % cells]
    return (a * (1 - fu) + b * fu) * (1 - fv) + (c * (1 - fu) + d * fu) * fv


def to_normal(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], axis=-1)            # OpenGL: +Y up (image rows go down, so dy flips)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


# --- hard: panel seams, rivets, scratches --------------------------------------------------------------------------------------------------
h = np.zeros((N, N), np.float32)
seam = np.zeros((N, N), np.float32)
xs = sorted({0, *rng.choice(np.arange(32, N - 32, 16), 3, replace=False).tolist()})
ys = sorted({0, *rng.choice(np.arange(32, N - 32, 16), 3, replace=False).tolist()})
for x in xs:
    seam[:, x % N] = 1.0
    seam[:, (x + 1) % N] = 1.0
for y in ys:
    seam[y % N, :] = 1.0
    seam[(y + 1) % N, :] = 1.0
for _ in range(10):                                                  # sub-panels: short seams inside the big panels
    if rng.random() < 0.5:
        x = int(rng.integers(0, N)); y0 = int(rng.integers(0, N)); ln = int(rng.integers(60, 200))
        seam[np.arange(y0, y0 + ln) % N, x] = 1.0
    else:
        y = int(rng.integers(0, N)); x0 = int(rng.integers(0, N)); ln = int(rng.integers(60, 200))
        seam[y, np.arange(x0, x0 + ln) % N] = 1.0
h -= blur(seam, 1.2) * 3.0
riv = np.zeros((N, N), np.float32)
for x in xs:
    for y in range(8, N, 24):
        for dx in (-6, 6):
            riv[y % N, (x + dx) % N] = 1.0
for y in ys:
    for x in range(8, N, 24):
        for dy in (-6, 6):
            riv[(y + dy) % N, x % N] = 1.0
h += blur(riv, 1.5) * 9.0
scr = np.zeros((N, N), np.float32)
for _ in range(260):                                                 # fine scratches, mostly along one direction (brushed)
    x0, y0 = rng.random() * N, rng.random() * N
    a = rng.normal(0.35, 0.5)
    ln = rng.random() * 50 + 8
    for t in np.linspace(0, ln, int(ln * 2)):
        scr[int(y0 + np.sin(a) * t) % N, int(x0 + np.cos(a) * t) % N] = 1.0
h -= blur(scr, 0.7) * 0.6
h += (value_noise(64) - 0.5) * 0.25 + (value_noise(16) - 0.5) * 0.4
Image.fromarray(to_normal(h, 2.2)).save(os.path.join(OUT, "foe_w135_detail_hard.png"))

# --- skin: cellular scales with pores -------------------------------------------------------------------------------------------------------
cells = 22
pts = rng.random((cells * cells, 2)).astype(np.float32) * N
d1 = np.full((N, N), 1e9, np.float32)
d2 = np.full((N, N), 1e9, np.float32)
for px, py in pts:
    dxs = np.abs(xx - px); dxs = np.minimum(dxs, N - dxs)
    dys = np.abs(yy - py); dys = np.minimum(dys, N - dys)
    d = np.sqrt(dxs * dxs + dys * dys)
    m = d < d1
    d2 = np.where(m, d1, np.minimum(d2, d))
    d1 = np.where(m, d, d1)
edge = np.clip((d2 - d1) / 6.0, 0, 1)
h = edge ** 0.6 * 2.0 - d1 / 40.0
pores = (rng.random((N, N)) < 0.004).astype(np.float32)
h -= blur(pores, 1.0) * 6.0
h += (value_noise(48) - 0.5) * 0.4
Image.fromarray(to_normal(h, 1.6)).save(os.path.join(OUT, "foe_w135_detail_skin.png"))
print("W135 detail maps written to", OUT)
