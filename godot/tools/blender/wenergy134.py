"""Wave 134 (w134-weapons, owner round 9): the models of the four new energy weapons, our own shapes (no copy of any game's silhouette). Conventions of wexotic.py: the muzzle at d = 0, distances behind
it, z = 0 the bore axis, x to the right; smooth lofted shells, lathed emitters and swept blades (no boxes for the forms that should be round).

  solar   SOLAR BOLTCASTER  a teardrop shell, a SUN DISC emitter (a ring of spokes round a lens), louvred heat fins along both flanks (the vents that open), a glowing heat strip on the spine
  hex     HEXCHARGE PISTOL  a hexagonal barrel shroud, a cage of three hex rings round a charging orb in front of the slide, a fat lofted grip frame
  fang    EMBERFANG BLADE   a single long curved crescent blade (crimson core inside a darker sheath edge) out of a hilt with a closed KNUCKLE RING, a back spur
  zenith  ZENITH LONGBEAM three rods at 120 degrees round a beam channel, capacitor rings, a long scope, a slim lofted body and a skeleton stock
"""
import math

import numpy as np

import weaponlib as wl
from wparts import rbox, tube, lathe_d, side_w, vent_row, rail, optic, stock, pistol_grip, trigger_group, screw, seam
import wexotic as we


def _shell(g, secs, st, ch=(0.003, 0.003)):
    we.fuselage(g, secs, st, ch=ch)


def _hex_ring(g, d, r, rt, st, z=0.0):
    """A hexagonal ring (six short rods) round the bore at distance d."""
    for k in range(6):
        a0 = math.pi / 6 + k * math.pi / 3
        a1 = a0 + math.pi / 3
        p0 = (math.cos(a0) * r, -d, z + math.sin(a0) * r)
        p1 = (math.cos(a1) * r, -d, z + math.sin(a1) * r)
        g.cyl(p0, p1, rt, st, n=6)


def solar(g, pal, s):
    bd, dk, mt, gl, ac = pal["body"], pal["dark"], pal["metal"], pal["glow"], pal["accent"]
    # the sun disc: a lens in a ring of eight spokes, a rim torus
    R = 0.034
    lathe_d(g, [(0.0, 0.012), (0.006, 0.016), (0.014, 0.016), (0.02, 0.012)], pal["lens_glow"], n=16)
    g.torus((0.0, -0.008, 0.0), R, 0.0042, gl, n=20, m=8)
    g.torus((0.0, -0.016, 0.0), R * 0.86, 0.003, dk, n=18, m=6)
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        g.cyl((math.cos(a) * 0.014, -0.012, math.sin(a) * 0.014), (math.cos(a) * R, -0.01, math.sin(a) * R), 0.0028, mt, r1=0.0018, n=6)
    tube(g, 0.016, 0.06, 0.017, dk, n=16, ch=0.002)
    for k in range(3):
        g.torus((0.0, -(0.028 + k * 0.011), 0.0), 0.0185, 0.0024, gl if k == 1 else mt, n=16, m=6)
    # the teardrop shell: narrow at the emitter, swelling over the core, tapering into the grip
    d0 = 0.055
    L = 0.36
    secs = [(d0, 0.036, 0.034, 0.0, 0.012), (d0 + L * 0.22, 0.056, 0.058, 0.006, 0.02), (d0 + L * 0.5, 0.066, 0.074, 0.01, 0.026), (d0 + L * 0.8, 0.058, 0.066, 0.006, 0.022),
            (d0 + L, 0.04, 0.05, 0.0, 0.014)]
    _shell(g, secs, bd)
    # louvred heat fins on both flanks (the vent the game opens on an overheat)
    for sx in (-1.0, 1.0):
        for k in range(6):
            dd = d0 + L * 0.3 + k * 0.022
            g.box((sx * 0.036, -dd, 0.012), (0.012, 0.006, 0.04), dk, r=0.0015)
            g.box((sx * 0.0305, -(dd + 0.011), 0.012), (0.0012, 0.01, 0.032), gl if k % 2 == 0 else dk)
        side_w(g, [(d0 + L * 0.12, -0.016), (d0 + L * 0.22, 0.02), (d0 + L * 0.28, 0.02), (d0 + L * 0.25, -0.018)], 0.004, ac, x=sx * 0.03, ch=0.001)
        seam(g, d0 + L * 0.2, d0 + L * 0.9, -0.022, -0.02, sx * 0.03, dk)
        screw(g, (sx * 0.031, -(d0 + L * 0.86), 0.004), pal["bright"], axis="x")
    # the heat strip on the spine and a low dorsal fin
    g.box((0.0, -(d0 + L * 0.5), 0.047), (0.007, L * 0.62, 0.0022), gl)
    side_w(g, [(d0 + L * 0.3, 0.046), (d0 + L * 0.42, 0.062), (d0 + L * 0.7, 0.06), (d0 + L * 0.78, 0.046)], 0.006, bd, ch=0.0015)
    # the core window under the shell's belly
    g.cyl((0.0, -(d0 + L * 0.42), -0.03), (0.0, -(d0 + L * 0.64), -0.03), 0.012, gl, n=12, chamfer=0.002)
    rbox(g, d0 + L * 0.38, d0 + L * 0.68, -0.042, -0.02, 0.03, dk, r=0.006, ch=0.002)
    # grip, trigger, a short stock
    gd = d0 + L * 0.72
    gpos = pistol_grip(g, "std", gd, -0.03, pal, w=0.034, h=0.095, rake=0.3)
    trigger_group(g, gd, -0.03, pal, guard_len=0.055, guard_drop=0.034)
    tail = d0 + L
    _shell(g, [(tail - 0.01, 0.04, 0.05, 0.0, 0.014), (tail + 0.06, 0.034, 0.044, 0.002, 0.012), (tail + 0.13, 0.036, 0.07, -0.006, 0.014), (tail + 0.17, 0.038, 0.088, -0.01, 0.014)], pal["frame"])
    rbox(g, tail + 0.168, tail + 0.18, -0.054, 0.034, 0.04, pal["rub"], r=0.006)
    g.box((0.0, -(tail + 0.1), 0.026), (0.006, 0.1, 0.002), gl)
    butt = tail + 0.18
    # a slim ring sight on the dorsal fin
    g.torus((0.0, -(d0 + L * 0.66), 0.074), 0.011, 0.0022, gl, n=14, m=6)
    g.cyl((0.0, -(d0 + L * 0.66), 0.06), (0.0, -(d0 + L * 0.66), 0.063), 0.004, dk, n=6)
    lens = {"lens": (0.0, -(d0 + L * 0.66), 0.074)}
    g.mark("gr", (0.0, -gpos[0], gpos[1]))
    g.mark("gl", (0.0, -(d0 + L * 0.16), -0.03))
    g.mark("eject", (0.036, -(d0 + L * 0.45), 0.012))
    g.mark("mag", (0.0, -(d0 + L * 0.53), -0.03))
    g.mark("aim", (0.0, -(d0 + L * 0.7), 0.09))
    g.mark("optic", lens["lens"] if lens else (0.0, -(d0 + L * 0.7), 0.08))
    g.mark("laser", (0.0, -0.03, -0.02))
    return {"length": butt, "butt": butt, "grip_d": gpos[0], "muz_ext": 0.0}


def hex_pistol(g, pal, s):
    bd, dk, mt, gl, ac = pal["body"], pal["dark"], pal["metal"], pal["glow"], pal["accent"]
    # a hexagonal shroud (a six-sided lathe) with a glowing bore
    lathe_d(g, [(0.0, 0.011), (0.004, 0.015), (0.05, 0.015), (0.056, 0.019), (0.066, 0.019), (0.07, 0.014)], mt, n=6, hard=(1, 2, 3, 4))
    tube(g, -0.002, 0.01, 0.0075, gl, n=10)
    for dd in (0.014, 0.028, 0.042):
        _hex_ring(g, dd, 0.0158, 0.0018, gl)
    # the charging cage: three hex rings round an orb, held by the slide
    for k, dd in enumerate((0.078, 0.096, 0.114)):
        _hex_ring(g, dd, 0.026 - 0.002 * abs(k - 1), 0.0026, mt if k != 1 else gl, z=0.0)
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3
        g.cyl((math.cos(a) * 0.024, -0.078, math.sin(a) * 0.024), (math.cos(a) * 0.024, -0.124, math.sin(a) * 0.024), 0.0022, dk, n=6)
    g.sphere((0.0, -0.1, 0.0), 0.014, gl, n=12)
    # the slide: a lofted body, wider at the back, with a violet accent wing
    d0 = 0.124
    L = 0.13
    _shell(g, [(d0, 0.036, 0.036, 0.002, 0.012), (d0 + L * 0.4, 0.042, 0.044, 0.004, 0.014), (d0 + L, 0.038, 0.042, 0.004, 0.012)], bd)
    for sx in (-1.0, 1.0):
        side_w(g, [(d0 + 0.01, -0.006), (d0 + L * 0.5, 0.014), (d0 + L * 0.9, 0.01), (d0 + L * 0.8, -0.01)], 0.003, ac, x=sx * 0.0215, ch=0.0008)
        g.box((sx * 0.0222, -(d0 + L * 0.5), 0.012), (0.0012, L * 0.5, 0.0035), gl)
        vent_row(g, d0 + L * 0.62, d0 + L * 0.92, 0.0, sx * 0.0212, dk, n=3, h=0.01, w=0.004, both=False)
    g.box((0.0, -(d0 + L * 0.5), 0.0265), (0.006, L * 0.7, 0.002), gl)
    # a coil under the slide (the capacitor that charges)
    for k in range(5):
        g.torus((0.0, -(d0 + 0.012 + k * 0.014), -0.026), 0.009, 0.0024, pal["coil"], n=12, m=5)
    tube(g, d0, d0 + 0.08, 0.006, dk, z=-0.026, n=8)
    # a fat grip frame
    gd = d0 + L - 0.045
    gpos = pistol_grip(g, "std", gd, -0.02, pal, w=0.034, h=0.1, rake=0.28)
    trigger_group(g, gd, -0.02, pal, guard_len=0.05, guard_drop=0.032)
    g.box((0.0, -(d0 + L * 0.85), 0.03), (0.012, 0.01, 0.01), dk, r=0.002)
    g.mark("gr", (0.0, -gpos[0], gpos[1]))
    g.mark("gl", (-0.004, -(gpos[0] + 0.012), gpos[1] - 0.012))
    g.mark("eject", (0.022, -(d0 + L * 0.35), 0.01))
    g.mark("mag", (0.0, -gpos[0], gpos[1] - 0.04))
    g.mark("aim", (0.0, -(d0 + L * 0.6), 0.045))
    g.mark("optic", (0.0, -(d0 + L * 0.85), 0.04))
    g.mark("laser", (0.0, -0.02, -0.02))
    return {"length": d0 + L + 0.02, "butt": d0 + L, "grip_d": gpos[0], "muz_ext": 0.0}


def fang(g, pal, s):
    dk, mt, gl = pal["dark"], pal["metal"], pal["glow"]
    Lb = s.get("blade", 0.78)
    Lh = s.get("hilt", 0.24)
    # the crescent: a long path that curves up toward the tip and bows forward in the middle
    path = []
    n = 13
    for i in range(n):
        t = i / (n - 1)                                     # 0 at the tip, 1 at the base
        path.append((0.0, -(Lb * t), 0.17 * (1.0 - t) ** 2 + 0.03 * math.sin(math.pi * t)))

    def outline_core(t, w0=0.05, th=0.011):
        k = min(1.0, t / 0.22) ** 0.7 if t < 0.22 else 1.0
        ww = w0 * max(k, 0.03) * (0.75 + 0.55 * math.sin(math.pi * min(t, 1.0)))
        tt = th * max(k, 0.2)
        pts = [(-ww * 0.5, 0.0), (-ww * 0.1, tt * 0.5), (ww * 0.5, tt * 0.3), (ww * 0.5, -tt * 0.3), (-ww * 0.1, -tt * 0.5)]
        return wl.outline_poly(pts[::-1], hard=True)

    g.sweep(path, lambda t: outline_core(t), gl, up=(1, 0, 0), caps=(False, True))                       # the glowing core of the blade
    sheath = [(x, y, z - 0.004) for (x, y, z) in path[4:]]
    g.sweep(sheath, lambda t: outline_core(0.4 + t * 0.6, 0.024, 0.016), pal["metal"], up=(1, 0, 0), caps=(True, True))   # a dark spine along the back half
    # the emitter collar where the blade leaves the hilt
    lathe_d(g, [(Lb - 0.03, 0.012), (Lb - 0.015, 0.022), (Lb + 0.01, 0.022), (Lb + 0.02, 0.016)], mt, n=14, hard=(1, 2))
    g.torus((0.0, -(Lb - 0.012), 0.0), 0.022, 0.003, gl, n=16, m=6)
    # the hilt with a wrap and a closed knuckle ring (a loop from the collar to the pommel, on the edge side)
    tube(g, Lb + 0.02, Lb + Lh, 0.0145, pal["rub"], n=12, ch=0.001)
    if g.fine:
        for k in range(int(Lh / 0.02)):
            dd = Lb + 0.03 + k * 0.02
            if dd + 0.005 > Lb + Lh:
                break
            tube(g, dd, dd + 0.004, 0.0155, dk, n=12)
    ring = []
    for i in range(12):
        a = math.pi * i / 11
        ring.append((0.0, -(Lb + 0.02 + (Lh - 0.03) * (1 - math.cos(a)) * 0.5), -0.016 - 0.05 * math.sin(a)))
    g.sweep(ring, lambda t: wl.outline_circle(0.0055, 8), mt, up=(1, 0, 0))
    g.box((0.0, -(Lb + Lh * 0.5), -0.064), (0.004, Lh * 0.5, 0.003), gl)
    g.sphere((0.0, -(Lb + Lh + 0.012), 0.0), 0.02, mt, n=10, squash=(1.0, 0.8, 1.0))
    g.sphere((0.0, -(Lb + Lh + 0.026), 0.0), 0.007, gl, n=8)
    # a short back spur behind the collar
    g.cyl((0.0, -(Lb + 0.005), 0.018), (0.0, -(Lb - 0.06), 0.05), 0.006, mt, r1=0.0015, n=8)
    g.mark("gr", (0.0, -(Lb + Lh * 0.32), 0.0))
    g.mark("gl", (0.0, -(Lb + Lh * 0.78), 0.0))
    g.mark("eject", (0.0, -(Lb + 0.01), 0.02))
    g.mark("mag", (0.0, -(Lb + Lh * 0.5), -0.02))
    g.mark("aim", (0.0, -(Lb * 0.5), 0.06))
    g.mark("optic", (0.0, -(Lb + 0.02), 0.03))
    g.mark("laser", (0.0, -0.02, 0.0))
    return {"length": Lb + Lh + 0.04}


def zenith(g, pal, s):
    bd, dk, mt, gl, ac = pal["body"], pal["dark"], pal["metal"], pal["glow"], pal["accent"]
    F = 0.42                                                      # the barrel assembly length
    # three rods at 120 degrees round a glowing beam channel
    g.cyl((0.0, 0.0, 0.0), (0.0, -F, 0.0), 0.0045, gl, n=10)
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3
        x, z = math.cos(a) * 0.017, math.sin(a) * 0.017
        g.cyl((x, 0.004, z), (x, -(F + 0.02), z), 0.0052, mt, n=8, chamfer=0.001)
    # capacitor rings along the rods (bigger toward the body) and a crown at the muzzle
    for k in range(5):
        dd = 0.05 + k * 0.075
        g.torus((0.0, -dd, 0.0), 0.022 + 0.002 * k, 0.0034, gl if k % 2 == 0 else dk, n=18, m=6)
    lathe_d(g, [(-0.004, 0.02), (0.0, 0.026), (0.018, 0.026), (0.024, 0.02)], dk, n=18, hard=(1, 2))
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3 + math.pi / 3
        g.cyl((math.cos(a) * 0.024, 0.0, math.sin(a) * 0.024), (math.cos(a) * 0.03, 0.012, math.sin(a) * 0.03), 0.004, ac, r1=0.002, n=6)
    # the slim body
    d0 = F
    L = 0.34
    _shell(g, [(d0 - 0.02, 0.04, 0.04, 0.0, 0.014), (d0 + L * 0.25, 0.054, 0.066, 0.006, 0.018), (d0 + L * 0.7, 0.054, 0.07, 0.008, 0.018), (d0 + L, 0.044, 0.056, 0.002, 0.014)], bd)
    for sx in (-1.0, 1.0):
        side_w(g, [(d0 + 0.02, -0.012), (d0 + L * 0.3, 0.022), (d0 + L * 0.6, 0.02), (d0 + L * 0.5, -0.016)], 0.004, ac, x=sx * 0.027, ch=0.001)
        g.box((sx * 0.0278, -(d0 + L * 0.72), 0.0), (0.0012, L * 0.3, 0.012), gl)
        seam(g, d0 + L * 0.1, d0 + L * 0.95, -0.02, -0.018, sx * 0.027, dk)
    # the charge meter: a row of glowing cells on the left flank
    for k in range(5):
        g.box((-0.0285, -(d0 + L * 0.35 + k * 0.016), 0.026), (0.0016, 0.011, 0.006), gl)
    # the long scope on a rail
    rail(g, d0 + 0.02, d0 + L * 0.9, 0.04, dk, w=0.02, h=0.006, pitch=0.014)
    lens = optic(g, "scope", d0 + L * 0.45, 0.04, pal, length=0.26)
    # grip, trigger, a skeleton stock
    gd = d0 + L * 0.66
    gpos = pistol_grip(g, "std", gd, -0.028, pal, w=0.034, h=0.095, rake=0.3)
    trigger_group(g, gd, -0.028, pal, guard_len=0.06, guard_drop=0.034)
    butt = stock(g, "skeleton", d0 + L - 0.008, pal, top=0.026, drop=-0.03, w=0.034, length=0.24)
    g.mark("gr", (0.0, -gpos[0], gpos[1]))
    g.mark("gl", (0.0, -(d0 - 0.06), -0.03))
    g.mark("eject", (0.027, -(d0 + L * 0.4), 0.01))
    g.mark("mag", (0.0, -(d0 + L * 0.45), -0.03))
    g.mark("aim", (0.0, -(d0 + L * 0.45), 0.1))
    g.mark("optic", lens["lens"] if lens else (0.0, -(d0 + L * 0.45), 0.08))
    g.mark("laser", (0.0, -0.03, -0.02))
    return {"length": butt, "butt": butt, "grip_d": gpos[0], "muz_ext": 0.0}


def build(g, pal, s):
    return {"solar": solar, "hex": hex_pistol, "fang": fang, "zenith": zenith}[s.get("model", "solar")](g, pal, s)
