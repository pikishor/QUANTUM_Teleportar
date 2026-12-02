"""Moon rover, wave 136 remodel (w136-leftovers: the old chunky kit rover was graded C / C+): 2.3 x 1.9 x 2.0 m, the same footprint and wheel places as car_rover.glb.
A low painted chassis tub with flared fenders over four mesh wheels, a pressurised two-seat cab pod with a wrap-round glass front and a hatch ring, a roll cage of bent tubes,
a mast with a high-gain dish and a whip antenna, a rear rack with gas bottles and a cargo box, side lamp pods and a glowing step strip. Nodes: Body (+ Body_LOD1),
WheelFL / WheelFR / WheelRL / WheelRR pivoted at their axles. Front = +Y in Blender (-Z in Godot). Original model (no third-party source).
Run:  .venv-tools/bin/python tools/blender/model_car_rover_w136.py   -> assets/models/car_rover_w136.glb"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carlib import add_glow, glow_beam, glow_disc, glow_ellipse  # noqa: E402
from helpers import Part, export_model, hexc, make_material, new_scene, ring_se  # noqa: E402
from lodlib import make_lod1, tri_count  # noqa: E402
from vehlib import glow_mat, lamp_rig, wheel_part  # noqa: E402

NAME = "car_rover_w136"
R = 0.31
XW, YF, YR = 0.846, 0.906, -0.881        # wheel centres (the old model's)
UG = "#ffb23a"

new_scene()
body = make_material("Body", tex="paint", color=hexc("#d8d6cf"))
glass = make_material("Glass", tex="glass", color=(0.012, 0.02, 0.026))
trim = make_material("Trim", tex="rubber")
chrome = make_material("Chrome", tex="steel")
chit = make_material("Chitin", tex="chitin")
head = make_material("Headlights", emit=hexc("#fff4dc"), emit_strength=3.0)
tail = make_material("Taillights", emit=hexc("#ff1020"), emit_strength=2.6)
under = make_material("Underglow", emit=hexc(UG), emit_strength=2.0)
glow = glow_mat(UG)
T_black, T_dark, T_steel, T_or = hexc("#1b1d1f"), hexc("#34383c"), hexc("#a9b0b6"), hexc("#d9792a")
GL = (0.012, 0.02, 0.026)

P = Part("Body", seed=136)


def ring(y, zc, rx, rz, n=16, exp=2.6):
    return ring_se(0, y, zc, rx, rz, n, exp, plane="xz")


# ---- chassis tub: a low lofted pan between the wheels, a skid plate under it
P.loft([ring(-1.12, 0.55, 0.5, 0.14), ring(-0.95, 0.56, 0.62, 0.2), ring(-0.4, 0.56, 0.66, 0.22), ring(0.4, 0.56, 0.66, 0.22), ring(0.95, 0.56, 0.6, 0.2),
        ring(1.13, 0.54, 0.46, 0.13)], mat=body, caps=(True, True), sharp=70.0)
P.box((1.0, 2.0, 0.05), (0, 0.0, 0.32), mat=chrome, tint=T_dark, bevel=0.015)
for sx in (1, -1):                                                   # side sills with the step strip
    P.box((0.08, 1.2, 0.12), (sx * 0.66, 0.0, 0.45), mat=trim, tint=T_black, bevel=0.02, bsegs=2)
    P.box((0.012, 1.0, 0.02), (sx * 0.705, 0.0, 0.47), mat=glow)
# ---- fenders: an arched shell over each wheel (open below), orange warning edge
for sx in (1, -1):
    for yy in (YF, YR):
        rings = []                                                  # a smooth arched shell: a thin 0.32 x 0.04 m section swept over the wheel
        for k in range(13):
            a = math.pi * k / 12
            ri, ro = R + 0.08, R + 0.12
            x0, x1 = sx * (XW - 0.17), sx * (XW + 0.15)
            ci, si = math.cos(a), math.sin(a)
            rings.append([(x0, yy + ci * ri, R + si * ri), (x1, yy + ci * ri, R + si * ri), (x1, yy + ci * ro, R + si * ro), (x0, yy + ci * ro, R + si * ro)])
        P.loft(rings, mat=body, caps=(True, True), sharp=50.0)
        P.torus(R + 0.11, 0.018, (sx * (XW - 0.15), yy, R), rot=(0, 90, 0), mat=body, tint=T_or, segs=24, sides=5)
        P.rod((sx * (XW - 0.16), yy, R), (sx * 0.5, yy, R), 0.035, mat=chrome, tint=T_steel, segs=8)       # half shaft
        P.box((0.12, 0.08, 0.3), (sx * 0.56, yy, 0.45), mat=chrome, tint=T_dark, bevel=0.01, rot=(0, sx * 20, 0))      # strut
# ---- the cab pod: a rounded pressurised shell, glass wrap-round front, a hatch ring at the back
P.loft([ring(-0.75, 1.12, 0.56, 0.38), ring(-0.55, 1.2, 0.66, 0.5), ring(-0.1, 1.24, 0.7, 0.56), ring(0.25, 1.22, 0.68, 0.52), ring(0.45, 1.16, 0.6, 0.44)],
       mat=body, caps=(True, False), sharp=70.0)
P.loft([ring(0.45, 1.16, 0.6, 0.44), ring(0.62, 1.12, 0.55, 0.38), ring(0.78, 1.04, 0.42, 0.28), ring(0.86, 0.98, 0.24, 0.16)], mat=glass, tint=GL, caps=(False, True), sharp=70.0)
P.torus(0.5, 0.03, (0, 0.45, 1.16), rot=(90, 0, 0), mat=chrome, tint=T_steel, segs=28, sides=6)        # glass frame
P.torus(0.3, 0.035, (0, -0.76, 1.15), rot=(90, 0, 0), mat=chrome, tint=T_steel, segs=24, sides=6)      # rear hatch ring
P.cyl(0.27, 0.03, (0, -0.77, 1.15), axis="y", mat=chit, tint=T_dark, segs=20)
for sx in (1, -1):                                                   # side portholes
    P.torus(0.13, 0.02, (sx * 0.69, -0.2, 1.3), rot=(0, 90, 0), mat=chrome, tint=T_steel, segs=18, sides=5)
    P.cyl(0.115, 0.02, (sx * 0.69, -0.2, 1.3), axis="x", mat=glass, tint=GL, segs=16)
    P.box((0.03, 0.6, 0.06), (sx * 0.7, 0.1, 0.96), mat=body, tint=T_or, bevel=0.01)                   # orange stripe
# ---- the roll cage: two hoops and a top rail over the cab
for yy in (-0.55, 0.3):
    pts = []
    for k in range(9):
        a = math.pi * k / 8
        pts.append((math.cos(a) * 0.74, yy, 1.18 + math.sin(a) * 0.62))
    for k in range(8):
        P.rod(pts[k], pts[k + 1], 0.03, mat=chrome, tint=T_steel, segs=8)
for sx in (-0.4, 0.4):
    P.rod((sx, -0.55, 1.18 + math.sqrt(max(0.0, 0.74 ** 2 - sx * sx)) * 0.62 / 0.74), (sx, 0.3, 1.18 + math.sqrt(max(0.0, 0.74 ** 2 - sx * sx)) * 0.62 / 0.74), 0.028,
          mat=chrome, tint=T_steel, segs=8)
# ---- the mast: high-gain dish and a whip antenna (reaches 2.0 m)
P.rod((0.36, -0.62, 1.72), (0.36, -0.66, 1.92), 0.025, mat=chrome, tint=T_steel, segs=8)
P.revolve([(0.01, 0.0), (0.12, 0.02), (0.2, 0.06), (0.21, 0.07), (0.19, 0.075), (0.01, 0.035)], (0.36, -0.62, 1.93), mat=body, segs=20)
P.rod((0.36, -0.62, 1.97), (0.36, -0.62, 2.03), 0.008, mat=chrome, tint=T_steel, segs=6)
P.rod((-0.42, -0.66, 1.66), (-0.48, -0.72, 2.0), 0.006, mat=trim, tint=T_black, segs=5)
P.sphere(0.018, (-0.48, -0.72, 2.0), mat=glow, segs=8, rings=5)
# ---- the rear rack: gas bottles and a cargo box behind the cab
P.box((1.1, 0.34, 0.04), (0, -0.98, 0.74), mat=chrome, tint=T_dark, bevel=0.01)
for sx in (-0.34, -0.12):
    P.cyl(0.09, 0.42, (sx, -0.98, 0.98), mat=body, tint=hexc("#5f8fb3"), segs=14, bevel=0.01)
    P.sphere(0.09, (sx, -0.98, 1.19), mat=body, tint=hexc("#5f8fb3"), segs=14, rings=6)
P.box((0.4, 0.3, 0.3), (0.3, -0.98, 0.92), mat=chit, tint=T_dark, bevel=0.025, bsegs=2)
P.box((0.42, 0.012, 0.04), (0.3, -1.13, 1.0), mat=body, tint=T_or)
# ---- front: a bumper bar, lamp pods, a winch
P.box((1.2, 0.08, 0.1), (0, 1.12, 0.5), mat=trim, tint=T_black, bevel=0.02, bsegs=2)
P.cyl(0.07, 0.22, (0, 1.12, 0.62), axis="x", mat=chrome, tint=T_dark, segs=12)
for sx in (1, -1):
    P.cyl(0.075, 0.08, (sx * 0.42, 1.13, 0.72), axis="y", mat=trim, tint=T_black, segs=14, bevel=0.01)
    P.cyl(0.06, 0.012, (sx * 0.42, 1.175, 0.72), axis="y", mat=head, segs=12)
    P.box((0.1, 0.03, 0.04), (sx * 0.5, -1.13, 0.6), mat=tail, bevel=0.005)
P.box((0.9, 1.4, 0.012), (0, 0, 0.3), mat=under)

mats = dict(trim=trim, chrome=chrome)
wheels = []
for nm, sx, yy in (("WheelFL", -1, YF), ("WheelFR", 1, YF), ("WheelRL", -1, YR), ("WheelRR", 1, YR)):
    w = wheel_part(nm, sx * XW, yy, R, R, 0.26, mats, rim="#c9ccd0", spoke="#e0e2e5", spokes=6, seed=137 + len(wheels), ring=None)
    for k in range(12):                                                # chevron treads (a mesh tyre reads at 20 m)
        a = 2 * math.pi * k / 12
        c, s = math.cos(a), math.sin(a)
        w.bar((sx * XW - 0.12, yy + c * R * 1.01, R + s * R * 1.01), (sx * XW + 0.12, yy + c * R * 1.01, R + s * R * 1.01), 0.04, 0.02, mat=trim, tint=T_black,
              up=(0, c, s))
    wheels.append(w)

items = []
for sx in (1, -1):
    items.append(("Headlights", *glow_disc((sx * 0.42, 1.18, 0.72), (1, 0, 0), (0, 0, 1), 0.3, 0.13, 0.30)))
    items.append(("Headlights", *glow_beam(sx * 0.42, 1.2, 0.03, 6.0, 0.55, 2.2, 0.18)))
    items.append(("Taillights", *glow_disc((sx * 0.5, -1.15, 0.6), (1, 0, 0), (0, 0, 1), 0.24, 0.1, 0.30)))
items.append(("Underglow", *glow_ellipse((0.0, 0.0, 0.03), 1.1, 1.5, [(0.0, 0.25), (0.6, 0.45), (0.78, 0.22), (1.0, 0.0)])))


def finalize(parts_, objs_, extras_):
    lod = make_lod1(parts_[0].obj, 0.3)
    print("  LOD0 body %d tris, LOD1 %d tris" % (tri_count(parts_[0].obj), tri_count(lod)))
    add_glow(lod, items)
    add_glow(parts_[0].obj, items)
    return list(objs_) + list(extras_) + [lod]


print("  body tris %d, wheel tris %d" % (P.tri_count(), sum(w.tri_count() for w in wheels)))
rig = lamp_rig(2.3, 0.75, hexc(UG), head_z=0.72, fill_z=2.2, head_energy=2.2)
groups = {"paint": dict(base=NAME + "_paint", material="Body", size=512), "atlas": dict(base=NAME, material="Details", size=512)}
export_model(NAME, [P] + wheels, extras=rig, groups=groups, ao_dist=0.4, ao_strength=0.65, emit_strength=2.0, finalize=finalize,
             keep_vcol=("Headlights", "Taillights", "Underglow"))
