"""Hover skiff, wave 136 remodel (w136-leftovers: the old chunky kit skiff was graded C / C+): 5.2 x 1.85 x 1.4 m, the footprint of car_skiff.glb. No wheels (the game bobs a hover).
An open speedboat-like hull that flies: a lofted hull with a raked prow and chines, a teak-look deck, two bucket seats in tandem behind a curved windscreen, side rails,
two ducted lift fans at the stern (ring ducts, stators, blades, glowing cores), four glowing hover pads under the chines, nav lights, a tow eye and a rear spoiler.
Nodes: Body (+ Body_LOD1). Front = +Y in Blender (-Z in Godot). Original model (no third-party source).
Run:  .venv-tools/bin/python tools/blender/model_car_skiff_w136.py   -> assets/models/car_skiff_w136.glb"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carlib import add_glow, glow_beam, glow_disc, glow_ellipse  # noqa: E402
from helpers import Part, export_model, hexc, make_material, new_scene, ring_se  # noqa: E402
from lodlib import make_lod1, tri_count  # noqa: E402
from vehlib import glow_mat, lamp_rig  # noqa: E402

NAME = "car_skiff_w136"
UG = "#3af0ff"

new_scene()
body = make_material("Body", tex="paint", color=hexc("#2f6f8f"))
glass = make_material("Glass", tex="glass", color=(0.012, 0.02, 0.026))
trim = make_material("Trim", tex="rubber")
chrome = make_material("Chrome", tex="steel")
chit = make_material("Chitin", tex="chitin")
head = make_material("Headlights", emit=hexc("#e8fbff"), emit_strength=3.0)
tail = make_material("Taillights", emit=hexc("#ff1020"), emit_strength=2.6)
under = make_material("Underglow", emit=hexc(UG), emit_strength=2.0)
glow = glow_mat(UG)
T_black, T_dark, T_steel, T_deck, T_seat = hexc("#1b1d1f"), hexc("#2f3337"), hexc("#a9b0b6"), hexc("#7a5636"), hexc("#3a2e2a")
GL = (0.012, 0.02, 0.026)

P = Part("Body", seed=236)


def hull_ring(y, zb, zt, hw, keel):
    """A boat section at y: keel at zb (a V of depth `keel`), chines at hw, the gunwale at zt (the deck edge)."""
    pts = [(0.0, y, zb), (hw * 0.55, y, zb + keel * 0.55), (hw * 0.95, y, zb + keel), (hw, y, zb + keel + 0.08), (hw * 0.98, y, zt), (hw * 0.9, y, zt + 0.03),
           (-hw * 0.9, y, zt + 0.03), (-hw * 0.98, y, zt), (-hw, y, zb + keel + 0.08), (-hw * 0.95, y, zb + keel), (-hw * 0.55, y, zb + keel * 0.55)]
    return pts


# ---- hull: stern at y -2.55, the raked prow at +2.6 (the keel rises to the bow)
sections = [(-2.55, 0.38, 0.86, 0.88, 0.1), (-2.2, 0.34, 0.88, 0.92, 0.12), (-1.2, 0.3, 0.9, 0.92, 0.16), (0.0, 0.3, 0.9, 0.9, 0.18), (1.0, 0.34, 0.92, 0.82, 0.2),
            (1.8, 0.44, 0.95, 0.62, 0.22), (2.3, 0.58, 0.98, 0.36, 0.2), (2.6, 0.8, 1.0, 0.08, 0.1)]
P.loft([hull_ring(*sct) for sct in sections], mat=body, caps=(True, True), sharp=40.0)
# deck (teak-look planks), the cockpit well
for k in range(7):
    x = -0.66 + 0.22 * k
    P.box((0.2, 3.3, 0.02), (x, -0.55, 0.92), mat=chit, tint=T_deck if k % 2 else hexc("#6b4a2e"), bevel=0.004)
P.box((1.2, 1.9, 0.3), (0, -0.4, 0.82), mat=trim, tint=T_dark, bevel=0.04, bsegs=2)
# foredeck: a painted cowl with a glowing stripe and a tow eye
P.loft([ring_se(0, y, z, rx, rz, 14, 2.4, plane="xz") for (y, z, rx, rz) in ((0.6, 0.98, 0.8, 0.08), (1.2, 1.02, 0.72, 0.1), (1.9, 1.02, 0.5, 0.08), (2.45, 1.0, 0.16, 0.04))],
       mat=body, caps=(True, True), sharp=70.0)
P.rod((0.0, 1.0, 1.1), (0.0, 2.4, 1.05), 0.012, mat=glow, segs=5)
P.torus(0.05, 0.012, (0, 2.62, 0.82), rot=(0, 90, 0), mat=chrome, tint=T_steel, segs=12, sides=5)
# windscreen: a curved glass band on a chrome frame
P.loft([ring_se(0, 0.62, 1.05, 0.74, 0.02, 14, 2.6, plane="xz"), ring_se(0, 0.5, 1.28, 0.7, 0.02, 14, 2.6, plane="xz"), ring_se(0, 0.38, 1.42, 0.6, 0.02, 14, 2.6, plane="xz")],
       mat=glass, tint=GL, caps=(True, True), closed=True, sharp=80.0)
P.rod((-0.62, 0.38, 1.42), (0.62, 0.38, 1.42), 0.018, mat=chrome, tint=T_steel, segs=8)
for sx in (1, -1):
    P.rod((sx * 0.74, 0.62, 1.03), (sx * 0.62, 0.38, 1.42), 0.018, mat=chrome, tint=T_steel, segs=8)
# two bucket seats in tandem
for yy in (0.0, -1.0):
    P.box((0.56, 0.5, 0.14), (0, yy, 1.02), mat=chit, tint=T_seat, bevel=0.05, bsegs=3)
    P.box((0.56, 0.14, 0.62), (0, yy - 0.28, 1.32), mat=chit, tint=T_seat, bevel=0.05, bsegs=3, rot=(-12, 0, 0), top=(0.85, 1.0))
    P.box((0.3, 0.1, 0.16), (0, yy - 0.33, 1.72), mat=chit, tint=T_seat, bevel=0.04, bsegs=2, rot=(-12, 0, 0))
P.rod((0.0, 0.42, 0.96), (0.0, 0.3, 1.2), 0.025, mat=chrome, tint=T_dark, segs=8)                   # control column
P.torus(0.15, 0.02, (0.0, 0.28, 1.24), rot=(70, 0, 0), mat=trim, tint=T_black, segs=18, sides=5)
# side rails and chine strakes
for sx in (1, -1):
    for y0, y1 in ((-2.3, -1.2), (-1.2, 0.2)):
        P.rod((sx * 0.86, y0, 1.12), (sx * 0.86, y1, 1.12), 0.018, mat=chrome, tint=T_steel, segs=8)
    for yy in (-2.3, -1.75, -1.2, -0.5, 0.2):
        P.rod((sx * 0.86, yy, 0.92), (sx * 0.86, yy, 1.12), 0.014, mat=chrome, tint=T_steel, segs=6)
    P.rod((sx * 0.9, -2.4, 0.5), (sx * 0.75, 2.0, 0.6), 0.025, mat=trim, tint=T_black, segs=6)
    P.box((0.02, 3.0, 0.04), (sx * 0.915, -0.6, 0.66), mat=glow)
# hover pads under the chines
for sx in (1, -1):
    for yy in (1.3, -1.6):
        P.cyl(0.26, 0.1, (sx * 0.58, yy, 0.32), mat=chit, tint=T_dark, segs=18, bevel=0.02)
        P.torus(0.24, 0.02, (sx * 0.58, yy, 0.27), mat=chrome, tint=T_steel, segs=20, sides=4)
        P.cyl(0.2, 0.02, (sx * 0.58, yy, 0.26), mat=glow, segs=16)
# the stern: two ducted lift fans, a spoiler between them, tail lamps
for sx in (1, -1):
    c = (sx * 0.5, -2.62, 1.12)
    P.revolve([(0.36, -0.2), (0.42, -0.18), (0.44, 0.0), (0.42, 0.2), (0.37, 0.22), (0.36, 0.0)], c, mat=body, segs=28, closed=True)
    for k in range(4):                                                  # stators
        a = math.pi * 2 * k / 4 + 0.4
        P.bar((c[0], c[1], c[2]), (c[0] + math.cos(a) * 0.37, c[1], c[2] + math.sin(a) * 0.37), 0.04, 0.03, mat=chrome, tint=T_dark, up=(0, 1, 0))
    for k in range(7):                                                  # fan blades (pitched)
        a = math.pi * 2 * k / 7
        P.box((0.07, 0.015, 0.3), (c[0] + math.cos(a) * 0.19, c[1] + 0.06, c[2] + math.sin(a) * 0.19), mat=chrome, tint=T_steel, rot=(0, -math.degrees(a) + 90, 0), bevel=0.003)
    P.cyl(0.09, 0.16, (c[0], c[1] + 0.06, c[2]), axis="y", mat=chit, tint=T_dark, segs=14, bevel=0.01)
    P.cyl(0.06, 0.02, (c[0], c[1] - 0.03, c[2]), axis="y", mat=glow, segs=12)
    P.box((0.12, 0.3, 0.42), (sx * 0.5, -2.36, 0.88), mat=body, bevel=0.02, bsegs=2)                  # pylon
    P.box((0.16, 0.03, 0.05), (sx * 0.62, -2.57, 0.82), mat=tail, bevel=0.005)
P.box((1.5, 0.22, 0.04), (0, -2.65, 1.62), mat=body, bevel=0.012, rot=(8, 0, 0))
for sx in (1, -1):
    P.box((0.04, 0.2, 0.14), (sx * 0.74, -2.65, 1.56), mat=body, bevel=0.01)
# bow lamps
for sx in (1, -1):
    P.box((0.22, 0.05, 0.06), (sx * 0.34, 2.3, 0.86), mat=head, bevel=0.01, rot=(0, 0, -sx * 26), mirror=False)
    P.box((0.26, 0.07, 0.08), (sx * 0.34, 2.29, 0.86), mat=trim, tint=T_black, bevel=0.012, rot=(0, 0, -sx * 26))
P.box((1.2, 3.8, 0.012), (0, -0.2, 0.28), mat=under)

items = []
for sx in (1, -1):
    items.append(("Headlights", *glow_disc((sx * 0.34, 2.34, 0.86), (1, 0, 0), (0, 0, 1), 0.3, 0.12, 0.30)))
    items.append(("Headlights", *glow_beam(sx * 0.34, 2.36, 0.03, 6.5, 0.6, 2.2, 0.18)))
    items.append(("Taillights", *glow_disc((sx * 0.62, -2.6, 0.82), (1, 0, 0), (0, 0, 1), 0.26, 0.11, 0.30)))
items.append(("Underglow", *glow_ellipse((0.0, -0.2, 0.03), 1.8, 3.6, [(0.0, 0.3), (0.55, 0.5), (0.78, 0.26), (1.0, 0.0)])))


def finalize(parts_, objs_, extras_):
    lod = make_lod1(parts_[0].obj, 0.3)
    print("  LOD0 body %d tris, LOD1 %d tris" % (tri_count(parts_[0].obj), tri_count(lod)))
    add_glow(lod, items)
    add_glow(parts_[0].obj, items)
    return list(objs_) + list(extras_) + [lod]


print("  body tris %d" % P.tri_count())
rig = lamp_rig(5.2, 0.9, hexc(UG), head_x=0.0, head_z=0.86, fill_z=2.4)
groups = {"paint": dict(base=NAME + "_paint", material="Body", size=512), "atlas": dict(base=NAME, material="Details", size=512)}
export_model(NAME, [P], extras=rig, groups=groups, ao_dist=0.5, ao_strength=0.65, emit_strength=2.0, finalize=finalize,
             keep_vcol=("Headlights", "Taillights", "Underglow"))
