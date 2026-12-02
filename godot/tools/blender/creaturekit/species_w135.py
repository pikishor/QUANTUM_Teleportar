"""Wave 135 (w135-enemies): Blender bodies for the ten roster-2 enemies that were procedural primitives in the game (scripts/roster/roster_kit.gd: lofted 4-6 sided tubes,
boxes and ellipsoids, the "lego" look of owner round 9 item 5). Same sizes, palettes, silhouette ideas and weak-point places as the old bodies (so the hit spheres, muzzles and
the role colours of RosterSpecies stay true), now with real shapes: rounded armour plates, joints, pistons, panel seams, glowing details and the clips
idle walk run attack hit dead jump. Exported as assets/models/foes/r135_<id>.glb with the material data of pbr135 (metallic / roughness per piece, detail normal map UVs).

Blender axes: x = right, y = forward, z = up (game: x, -z, y). Facing +Y.
"""
import math
import os

import lib
import species
from pbr135 import CreatureW135


def g2b(p):
    """game body space (x right, y up, z back) -> Blender (x right, y forward, z up)"""
    return (p[0], -p[2], p[1])


def mul(c, k):
    return tuple(min(1.0, x * k) for x in c)


def _biped(name, P):
    """species.biped() built on a CreatureW135 (its pieces get a surface kind: skin for the body, the extras name their own)."""
    old = species.Creature
    species.Creature = CreatureW135
    try:
        c = species.biped(name, P)
    finally:
        species.Creature = old
    c.kind("chitin")
    return c


class Held:
    """Gear held in an AIM pose: the arm raised `A` degrees and the forearm `B` more (about the x axis), so a gun points forward. Parts are given where they sit IN THAT POSE
    (Blender axes, metres) and stored where they sit in the rest pose (they ride the forearm bone); aim(c) adds the pose to every clip but `dead`."""
    def __init__(self, c, side, A=40.0, B=24.0):
        from mathutils import Matrix, Vector
        self.M, self.V = Matrix, Vector
        self.c, self.side, self.A, self.B = c, side, A, B
        self.a0 = c.bones["arm_" + side]["head"].copy()
        self.a1 = c.bones["fore_" + side]["head"].copy()
        self.hand = self.fwd(c.bones["fore_" + side]["tail"])
        self.bones = ["fore_" + side]

    def _rx(self, v, d):
        return self.M.Rotation(math.radians(d), 3, "X") @ v

    def fwd(self, p):
        p = self.V(p)
        q = self.a1 + self._rx(p - self.a1, self.B)
        return self.a0 + self._rx(q - self.a0, self.A)

    def back(self, q):
        q = self.V(q)
        p1 = self.a0 + self._rx(q - self.a0, -self.A)
        return tuple(self.a1 + self._rx(p1 - self.a1, -self.B))

    def h(self, dx, dy, dz):
        """a point relative to the posed hand"""
        return (self.hand.x + dx, self.hand.y + dy, self.hand.z + dz)

    def _r(self, rot):
        return (rot[0] - self.A - self.B, rot[1], rot[2])

    def rbox(self, cen, size, col, rot=(0, 0, 0), **kw):
        self.c.rbox(self.back(cen), size, col, self.bones, self._r(rot), **kw)

    def plate(self, cen, size, col, rot=(0, 0, 0), **kw):
        self.c.plate(self.back(cen), size, col, self.bones, self._r(rot), **kw)

    def box(self, cen, size, col, rot=(0, 0, 0), **kw):
        self.c.box(self.back(cen), size, col, self.bones, self._r(rot), **kw)

    def ellipsoid(self, cen, r, col, rot=(0, 0, 0), **kw):
        self.c.ellipsoid(self.back(cen), r, col, self.bones, rot=self._r(rot), **kw)

    def ring(self, cen, r, w, col, rot=(0, 0, 0), **kw):
        self.c.ring(self.back(cen), r, w, col, self.bones, self._r(rot), **kw)

    def tube(self, pts, radii, col, **kw):
        self.c.tube([self.back(q) for q in pts], radii, col, self.bones, **kw)

    def cone(self, a, b, r, col, **kw):
        self.c.cone(self.back(a), self.back(b), r, col, self.bones, **kw)


def aim(c, poses):
    """poses: [(side, A, B)] added to every clip but `dead` (the gun stays up while walking; the dead clip lets the arms fall)."""
    for name in list(c.clips.keys()):
        if name == "dead":
            continue
        frames, fn, loop = c.clips[name]

        def wrapped(t, p, fn=fn):
            fn(t, p)
            for side, A, B in poses:
                p.rot("arm_" + side, x=A)
                p.rot("fore_" + side, x=B)
        c.clips[name] = (frames, wrapped, loop)


def tower_shield(c, L, sc, frame, pane, gl, h=1.5, w=1.2, curve=28.0, cells=True):
    """A real tower shield in the aim pose of Held L, centred at sc (posed Blender): a CURVED body of five thick staves (an arc, convex to the front), a heavy rim,
    a vision slit, a boss, rivets and emitter strips. Thickness 9-12 cm: it reads as a slab, not a card. (w136 perf: rounded at segs 6 / 5, about 1.4k triangles.)"""
    n = 5
    seg_w = w / n
    rad = (w / 2) / math.radians(curve)          # arc radius for the half-angle `curve`
    for i in range(n):
        a = math.radians(-curve + 2 * curve * (i + 0.5) / n)
        x = sc[0] + math.sin(a) * rad
        y = sc[1] - (rad - math.cos(a) * rad)         # the edges sweep back: convex to the front
        c.kind("paint")
        L.rbox((x, y, sc[2]), (seg_w * 1.04, 0.1, h * (0.97 if i in (0, n - 1) else 1.0)), pane if i % 2 else mul(pane, 0.9), rot=(0, 0, -math.degrees(a)), e=0.14, segs=8, rings=4)
    # the rim: top and bottom bands and two side bars, thicker than the staves
    for zz in (h / 2, -h / 2):
        for i in range(n):
            a = math.radians(-curve + 2 * curve * (i + 0.5) / n)
            x = sc[0] + math.sin(a) * rad
            y = sc[1] - (rad - math.cos(a) * rad) + 0.02
            c.kind("steel")
            L.rbox((x, y, sc[2] + zz), (seg_w * 1.08, 0.15, 0.1), frame, rot=(0, 0, -math.degrees(a)), e=0.2, segs=5, rings=2)
    for sx in (-1, 1):
        a = math.radians(sx * curve)
        x = sc[0] + math.sin(a) * rad
        y = sc[1] - (rad - math.cos(a) * rad) + 0.02
        c.kind("steel")
        L.rbox((x, y, sc[2]), (0.1, 0.15, h + 0.06), frame, rot=(0, 0, -math.degrees(a)), e=0.2, segs=5, rings=3)
        c.kind("glow")
        L.box((x - sx * 0.07, y + 0.08, sc[2]), (0.02, 0.02, h * 0.82), gl, glow=1.0)
    # the vision slit near the top, the boss in the middle, rivet rows
    c.kind("glass")
    L.box((sc[0], sc[1] + 0.06, sc[2] + h * 0.33), (w * 0.34, 0.02, 0.06), (0.05, 0.08, 0.1), glow=0.3)
    c.kind("steel")
    L.ellipsoid((sc[0], sc[1] + 0.07, sc[2] - 0.05), (0.2, 0.09, 0.2), frame, segs=10, rings=4)
    c.kind("glow")
    L.ellipsoid((sc[0], sc[1] + 0.13, sc[2] - 0.05), (0.08, 0.03, 0.08), gl, glow=1.0, segs=10, rings=3)
    if cells:
        c.kind("steel")
        for i in range(n):
            a = math.radians(-curve + 2 * curve * (i + 0.5) / n)
            x = sc[0] + math.sin(a) * rad
            y = sc[1] - (rad - math.cos(a) * rad) + 0.055
            for zz in (h * 0.42, -h * 0.42):
                L.ellipsoid((x, y, sc[2] + zz), (0.022, 0.015, 0.022), (0.7, 0.7, 0.72), segs=6, rings=3)


# ------------------------------------------------------------------------------------------------------------------------------------------------
# hive infantry: the parametric biped plus each one's gear
# ------------------------------------------------------------------------------------------------------------------------------------------------

def shield_bearer():
    skin, dark, cy = (0.2, 0.3, 0.34), (0.1, 0.16, 0.2), (0.3, 0.9, 1.0)
    c = _biped("r135_shield_bearer", {"skin": skin, "skin2": (0.26, 0.38, 0.42), "dark": dark, "plate": (0.62, 0.7, 0.72), "armor": (0.16, 0.24, 0.3), "glow": cy, "hunch": 0.08,
                                        "head": (0.11, 0.17, 0.1), "head_lift": -0.02, "eyes": 2, "plates": 4, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True,
                                        "fist": 0.1, "arm_r": 0.085, "leg_r": 0.13, "shoulder": 0.32, "stance": 0.24, "chest_w": 1.5, "s": (1.25, 1.15, 1.12), "rs": 1.35, "amp": 0.8, "ribs": 4, "armswing": 0.25,
                                        "skin_tris": 1500})
    # the glowing spine ridge on the back (the weak point, game (0, 1.35, 0.5))
    c.kind("chitin")
    for k in range(6):
        z = 1.78 - 0.13 * k
        c.cone((0, -0.32 - 0.02 * k, z), (0, -0.62 - 0.03 * k, z + 0.16), 0.07, (0.3, 0.22, 0.12), ["chest", "spine"], segs=5, tip_glow=1.0, color_tip=(1.0, 0.7, 0.3))
    c.kind("glow")
    c.tube([(0, -0.3, 1.86), (0, -0.36, 1.45), (0, -0.3, 1.1)], [0.05, 0.06, 0.04], (1.0, 0.7, 0.3), ["chest", "spine"], segs=6, glow=1.0)
    if os.environ.get("W136_OLD") == "1":
        # the tower shield on the left forearm (held up in front, the aim pose): an armoured frame, a hex-celled energy pane, an emitter boss
        L = Held(c, "l", 38.0, 30.0)
        sc = (-0.02, max(0.88, L.hand.y + 0.12), 1.15)
        frame = (0.18, 0.26, 0.3)
        c.kind("paint")
        L.plate((sc[0], sc[1], sc[2] + 0.72), (1.36, 0.16, 0.12), frame)
        L.plate((sc[0], sc[1], sc[2] - 0.72), (1.36, 0.16, 0.12), frame)
        for sx in (-1, 1):
            c.kind("paint")
            L.plate((sc[0] + sx * 0.66, sc[1], sc[2]), (0.12, 0.16, 1.5), frame)
            c.kind("glow")
            L.box((sc[0] + sx * 0.6, sc[1] + 0.09, sc[2]), (0.025, 0.02, 1.3), cy, glow=1.0)
        c.kind("glass")
        L.box(sc, (1.2, 0.04, 1.36), (0.1, 0.26, 0.32), glow=0.18)
        c.kind("glow")
        for i in range(5):                                                            # hex cell seams across the pane
            for j in range(4):
                x = sc[0] - 0.46 + 0.23 * i + (0.11 if j % 2 else 0.0)
                z = sc[2] - 0.5 + 0.33 * j
                if abs(x - sc[0]) < 0.58:
                    L.ring((x, sc[1] + 0.03, z), 0.1, 0.008, cy, rot=(90, 0, 0), glow=0.75, segs=6)
        c.kind("steel")
        L.ellipsoid((sc[0], sc[1] + 0.07, sc[2]), (0.17, 0.06, 0.17), (0.4, 0.5, 0.55), segs=12, rings=4)
        L.tube([L.h(0, 0, 0), (L.hand.x + 0.1, sc[1] - 0.05, L.hand.z)], [0.03, 0.03], (0.3, 0.35, 0.38), segs=6)     # the grip strut
        c.kind("glow")
        L.ellipsoid((sc[0], sc[1] + 0.11, sc[2]), (0.1, 0.03, 0.1), cy, glow=1.0, segs=10, rings=3)
    else:
        # w136-leftovers (critic w135: "a flat card with a printed hex pattern, the most lego piece left on screen"): a REAL tower shield, its own skinned node "Shield" of the glb:
        # a curved slab of five thick staves, a heavy steel rim, a vision slit, a boss, rivets and emitter strips, held up on the left forearm (the aim pose)
        import pbr135
        sh = pbr135.sub_of(c, "Shield")
        L = Held(sh, "l", 38.0, 30.0)
        sc = (-0.02, max(0.9, L.hand.y + 0.16), 1.15)
        tower_shield(sh, L, sc, (0.34, 0.4, 0.44), (0.2, 0.3, 0.34), cy, h=1.5, w=1.24, curve=30.0)
        sh.kind("steel")
        L.tube([L.h(0, 0, 0), (L.hand.x + 0.1, sc[1] - 0.06, L.hand.z)], [0.035, 0.035], (0.3, 0.35, 0.38), segs=6)     # the grip strut
        c.extra = [sh]
    # the plasma gun on the right forearm, pointing forward in the aim pose
    G = Held(c, "r")
    c.kind("gunmetal")
    G.rbox(G.h(0, 0.0, 0.02), (0.18, 0.34, 0.2), dark, e=0.3)
    G.tube([G.h(0, 0.12, 0.02), G.h(0, 0.4, 0.02), G.h(0, 0.62, 0.02)], [0.085, 0.07, 0.06], dark, segs=10)
    for yy in (0.22, 0.36, 0.5):
        c.kind("glow")
        G.ring(G.h(0, yy, 0.02), 0.08, 0.014, cy, rot=(90, 0, 0), glow=0.9, segs=12)
    c.kind("glow")
    G.ellipsoid(G.h(0, 0.64, 0.02), (0.055, 0.03, 0.055), cy, glow=1.0, segs=8, rings=3)
    aim(c, [("l", 38.0, 30.0), ("r", 40.0, 24.0)])
    return c


def jet_elite():
    skin, dark, fire = (0.3, 0.18, 0.4), (0.12, 0.08, 0.17), (1.0, 0.55, 0.15)
    c = _biped("r135_jet_elite", {"skin": skin, "skin2": (0.4, 0.26, 0.5), "dark": dark, "plate": (0.75, 0.62, 0.45), "armor": (0.2, 0.13, 0.26), "glow": fire, "hunch": 0.04,
                                   "head": (0.09, 0.19, 0.1), "eyes": 2, "plates": 2, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True, "crest": 1.0,
                                   "shoulder": 0.27, "s": (1.0, 1.0, 1.05), "rs": 1.05, "amp": 1.0, "chest_w": 1.2, "ribs": 3, "skin_tris": 1400, "armswing": 0.25})
    # the jetpack (the weak point, game (0, 1.3, 0.42)): a pack body, two turbine nozzles, two winglets, fuel lines
    c.kind("paint")
    c.rbox((0, -0.4, 1.36), (0.52, 0.26, 0.72), (0.22, 0.22, 0.26), ["chest", "spine"], e=0.25)
    c.plate((0, -0.54, 1.42), (0.4, 0.05, 0.5), (0.3, 0.28, 0.34), ["chest", "spine"])
    c.kind("glow")
    c.box((0, -0.57, 1.5), (0.3, 0.02, 0.04), fire, ["chest"], glow=1.0)
    for sx in (-1, 1):
        c.kind("steel")
        c.tube([(sx * 0.17, -0.44, 1.02), (sx * 0.17, -0.44, 0.78), (sx * 0.17, -0.44, 0.62)], [0.12, 0.13, 0.1], (0.3, 0.3, 0.34), ["spine", "hips"], segs=12)
        c.kind("glow")
        c.ring((sx * 0.17, -0.44, 0.62), 0.09, 0.02, fire, ["spine", "hips"], glow=1.0, segs=12)
        c.ellipsoid((sx * 0.17, -0.44, 0.63), (0.07, 0.07, 0.02), fire, ["spine", "hips"], glow=1.0, segs=10, rings=3)
        c.kind("paint")
        c.plate((sx * 0.5, -0.46, 1.62), (0.5, 0.05, 0.16), (0.24, 0.16, 0.3), ["chest"], rot=(0, sx * 28, 0), taper=(0.5, 1.0))
        c.kind("rubber")
        c.tube([(sx * 0.14, -0.3, 1.6), (sx * 0.24, -0.1, 1.5), (sx * 0.22, 0.05, 1.38)], [0.018, 0.018, 0.018], (0.08, 0.08, 0.1), ["chest"], segs=5)
    # a spike rifle held two-handed in the aim pose: receiver, barrel shroud, a glowing spine, a stock
    G = Held(c, "r")
    c.kind("gunmetal")
    G.rbox(G.h(-0.04, 0.05, 0.05), (0.1, 0.5, 0.14), dark, e=0.3)
    G.rbox(G.h(-0.04, -0.28, 0.03), (0.07, 0.24, 0.12), mul(dark, 1.3), e=0.35)
    G.tube([G.h(-0.04, 0.28, 0.07), G.h(-0.04, 0.62, 0.07)], [0.03, 0.022], dark, segs=8)
    c.kind("steel")
    G.ring(G.h(-0.04, 0.5, 0.07), 0.035, 0.008, (0.6, 0.6, 0.65), rot=(90, 0, 0), segs=8)
    c.kind("glow")
    G.box(G.h(0.005, 0.05, 0.1), (0.01, 0.38, 0.03), fire, glow=1.0)
    G.ellipsoid(G.h(-0.04, 0.63, 0.07), (0.025, 0.012, 0.025), fire, glow=1.0, segs=6, rings=3)
    aim(c, [("r", 40.0, 24.0), ("l", 46.0, 30.0)])
    return c


def veil_stalker():
    skin, dark, mg = (0.17, 0.2, 0.3), (0.07, 0.08, 0.14), (1.0, 0.2, 0.7)
    c = _biped("r135_veil_stalker", {"skin": skin, "skin2": (0.22, 0.25, 0.38), "dark": dark, "plate": (0.75, 0.78, 0.85), "armor": (0.1, 0.11, 0.18), "glow": mg, "hunch": 0.12,
                                      "head": (0.08, 0.2, 0.09), "eyes": 6, "plates": 3, "spines": 0, "tail": True, "blades": True, "tail_blade": True, "crest": 0.5, "angular": True,
                                      "s": (0.92, 1.0, 1.06), "rs": 0.85, "amp": 1.25, "leg_r": 0.075, "arm_r": 0.05, "strike": 1.2, "ribs": 3, "skin_tris": 1300})
    c.kind("chitin")
    for k in range(4):                                                            # the four back fins of the old body, now membranes between spines
        z = 1.66 - 0.15 * k
        c.cone((0, -0.18, z), (0, -0.62, z + 0.2), 0.05, dark, ["chest", "spine"], segs=5, tip_glow=0.8, color_tip=mg)
        c.box((0, -0.38, z + 0.08), (0.015, 0.36, 0.14), mul(dark, 1.4), ["chest", "spine"], rot=(-28, 0, 0), glow=0.12)
    return c


def plate_brute():
    skin, dark, amber = (0.42, 0.2, 0.16), (0.2, 0.1, 0.09), (1.0, 0.7, 0.2)
    c = _biped("r135_plate_brute", {"skin": skin, "skin2": (0.55, 0.28, 0.2), "dark": dark, "plate": (0.82, 0.76, 0.6), "armor": (0.3, 0.14, 0.11), "glow": amber, "hunch": 0.18,
                                     "head": (0.11, 0.15, 0.1), "head_lift": -0.06, "eyes": 2, "plates": 4, "spines": 6, "tail": False, "fist": 0.15, "arm_r": 0.11, "leg_r": 0.15,
                                     "shoulder": 0.32, "stance": 0.24, "chest_w": 1.7, "angular": True, "knees": True, "belly_glow": False, "s": (1.75, 1.45, 1.6), "rs": 1.8, "amp": 0.75,
                                     "strike": 1.1, "lean": 9.0, "skin_tris": 1700})
    # the core in the chest (game (0, 1.72, -0.62); the three bone plates of RosterKit.plate_mesh hang over it in the game)
    c.kind("glow")
    c.ellipsoid((0, 0.52, 1.72), (0.36, 0.14, 0.34), amber, ["chest", "spine"], glow=1.0, segs=14, rings=7)
    c.kind("chitin")
    for k in range(5):                                                            # ribs of dark chitin around the core
        a = -60 + 30 * k
        c.tube([(math.sin(math.radians(a)) * 0.44, 0.42 + 0.06 * math.cos(math.radians(a)), 1.72 + 0.4), (math.sin(math.radians(a)) * 0.5, 0.48, 1.72), (math.sin(math.radians(a)) * 0.44, 0.42, 1.72 - 0.4)],
               [0.035, 0.05, 0.035], dark, ["chest", "spine"], segs=6)
    c.extra = plate_brute_plates(c)
    return c


def plate_brute_plates(c):
    """The three breakable bone plates (RosterFoe._build_plates uses the glb nodes Plate_front / Plate_left / Plate_right): a curved breast plate with a gold rim over the core, and
    a layered pauldron with a horn on each shoulder."""
    import pbr135
    bone, gold, dark = (0.8, 0.74, 0.6), (1.0, 0.72, 0.2), (0.25, 0.12, 0.1)
    out = []
    f = pbr135.sub_of(c, "Plate_front")
    f.kind("chitin")
    for k, (z, w, t) in enumerate(((2.08, 0.98, 0.3), (1.8, 1.05, 0.32), (1.52, 0.92, 0.28))):     # three overlapping segments, the middle one proud
        f.plate((0, 0.66 + 0.03 * (k == 1), z), (w, 0.13, t), bone, ["chest"], rot=(-10 + 8 * k, 0, 0), taper=(0.92, 1.0))
    f.kind("paint")
    f.tube([(-0.5, 0.7, 2.2), (0, 0.76, 2.24), (0.5, 0.7, 2.2)], [0.03, 0.035, 0.03], gold, ["chest"], segs=6, glow=0.35)
    f.tube([(-0.46, 0.7, 1.4), (0, 0.76, 1.37), (0.46, 0.7, 1.4)], [0.03, 0.035, 0.03], gold, ["chest"], segs=6, glow=0.35)
    f.kind("chitin")
    f.cone((0, 0.76, 1.8), (0, 0.98, 1.82), 0.06, dark, ["chest"], segs=6, tip_glow=0.7, color_tip=gold)
    out.append(f)
    for sd, sx in (("left", -1), ("right", 1)):
        a0 = c.bones["arm_" + ("l" if sx < 0 else "r")]["head"]
        q = pbr135.sub_of(c, "Plate_" + sd)
        q.kind("chitin")
        for k in range(3):
            q.plate((a0.x + sx * (0.12 + 0.05 * k), a0.y, a0.z + 0.2 - 0.12 * k), (0.48 - 0.04 * k, 0.56 - 0.05 * k, 0.12), bone, ["arm_" + ("l" if sx < 0 else "r"), "chest"],
                    rot=(0, sx * (24 + 12 * k), 0), taper=(0.8, 0.9))
        q.kind("paint")
        q.ring((a0.x + sx * 0.16, a0.y, a0.z + 0.08), 0.22, 0.02, gold, ["arm_" + ("l" if sx < 0 else "r"), "chest"], rot=(0, sx * 30, 0), glow=0.3, segs=14)
        q.kind("chitin")
        q.cone((a0.x + sx * 0.1, a0.y - 0.05, a0.z + 0.26), (a0.x + sx * 0.3, a0.y - 0.15, a0.z + 0.85), 0.1, bone, ["arm_" + ("l" if sx < 0 else "r"), "chest"], segs=8, tip_glow=0.6, color_tip=gold)
        out.append(q)
    return out


def beam_sniper():
    skin, dark, cy = (0.82, 0.82, 0.78), (0.34, 0.34, 0.38), (0.35, 1.0, 1.0)
    c = _biped("r135_beam_sniper", {"skin": skin, "skin2": (0.9, 0.9, 0.86), "dark": dark, "plate": (0.2, 0.22, 0.26), "armor": (0.5, 0.52, 0.56), "glow": cy, "hunch": 0.02,
                                     "head": (0.09, 0.15, 0.13), "head_lift": 0.05, "eyes": 2, "plates": 2, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True,
                                     "s": (0.95, 1.0, 1.28), "rs": 0.95, "amp": 0.9, "leg_r": 0.075, "arm_r": 0.05, "armswing": 0.3, "chest_w": 1.1, "skin_tris": 1300})
    # one big lens in the face (the weak point, game (0, 2.15, -0.28))
    c.kind("steel")
    c.ring((0, 0.3, 2.16), 0.13, 0.03, dark, ["head"], rot=(90, 0, 0), segs=16)
    c.kind("glass")
    c.ellipsoid((0, 0.29, 2.16), (0.12, 0.04, 0.12), (0.05, 0.2, 0.22), ["head"], glow=0.5, segs=14, rings=5)
    c.kind("glow")
    c.ellipsoid((0, 0.31, 2.16), (0.06, 0.02, 0.06), cy, ["head"], glow=1.0, segs=10, rings=3)
    # the beam rifle held at the shoulder in the aim pose: a long shrouded barrel with cooling fins, a coil, a glowing emitter and a scope
    G = Held(c, "r", 44.0, 26.0)
    c.kind("gunmetal")
    G.rbox(G.h(-0.04, -0.12, 0.06), (0.12, 0.62, 0.16), dark, e=0.3)
    G.tube([G.h(-0.04, 0.18, 0.06), G.h(-0.04, 0.6, 0.06), G.h(-0.04, 0.95, 0.06)], [0.055, 0.045, 0.038], dark, segs=10)
    c.kind("steel")
    for k in range(6):
        G.ring(G.h(-0.04, 0.24 + 0.08 * k, 0.06), 0.065, 0.011, (0.6, 0.62, 0.66), rot=(90, 0, 0), segs=10)
    c.kind("glow")
    G.tube([G.h(-0.04, 0.8, 0.06), G.h(-0.04, 1.02, 0.06)], [0.04, 0.026], cy, segs=8, glow=1.0)
    c.kind("glass")
    G.tube([G.h(-0.04, -0.06, 0.18), G.h(-0.04, 0.16, 0.18)], [0.032, 0.032], (0.05, 0.2, 0.22), segs=8, glow=0.3)
    aim(c, [("r", 44.0, 26.0), ("l", 52.0, 34.0)])
    # a cape of three fins down the back
    c.kind("chitin")
    for k in range(3):
        c.plate((0, -0.18 - 0.04 * k, 1.85 - 0.28 * k), (0.42 - 0.08 * k, 0.04, 0.5), dark, ["chest", "spine"], rot=(-18, 0, 0), taper=(0.6, 1.0))
        c.kind("glow")
        c.box((0, -0.21 - 0.04 * k, 1.85 - 0.28 * k), (0.02, 0.02, 0.44), cy, ["chest", "spine"], rot=(-18, 0, 0), glow=0.7)
        c.kind("chitin")
    return c


# ------------------------------------------------------------------------------------------------------------------------------------------------
# hexapods: the hiveling (an alien bug) and the crawler (a spider mech) share the skeleton and the tripod gait
# ------------------------------------------------------------------------------------------------------------------------------------------------

def _hexa_bones(c, hip_z, legs, body_len):
    c.bone("root", (0, 0, 0), (0, 0, 0.1))
    c.bone("body", (0, -body_len * 0.5, hip_z), (0, body_len * 0.5, hip_z), "root")
    c.bone("head", (0, body_len * 0.5, hip_z), (0, body_len * 0.5 + 0.2, hip_z), "body")
    c.bone("tail", (0, -body_len * 0.5, hip_z), (0, -body_len * 0.5 - 0.3, hip_z + 0.1), "body")
    for i, (sd, hip, knee, foot) in enumerate(legs):
        c.bone("femur_" + sd, hip, knee, "body")
        c.bone("tibia_" + sd, knee, foot, "femur_" + sd)


def _hexa_clips(c, names, amp=1.0, lift=20.0, swing=22.0, bob=0.03):
    tri_a = {names[0], names[3], names[4]}                                          # tripod: front left, middle right, rear left

    def gait(a, rate):
        def fn(t, p):
            ph = 2.0 * math.pi * t
            for n in names:
                off = 0.0 if n in tri_a else math.pi
                s = math.sin(ph + off)
                up = max(0.0, math.cos(ph + off))
                p.rot("femur_" + n, z=a * swing * s * (1 if n.endswith("l") else -1), y=-a * lift * up * (1 if n.endswith("l") else -1))
                p.rot("tibia_" + n, y=a * lift * 0.5 * up * (1 if n.endswith("l") else -1))
            p.move("root", z=bob * a * abs(math.sin(ph * 2.0)))
            p.rot("body", z=a * 2.0 * math.sin(ph))
            p.rot("head", z=-a * 4.0 * math.sin(ph))
            p.rot("tail", z=a * 6.0 * math.sin(ph + 0.6))
        return fn
    c.clip("walk", 20, gait(amp, 1.0))
    c.clip("run", 12, gait(amp * 1.3, 1.6))

    def idle(t, p):
        ph = 2.0 * math.pi * t
        p.rot("head", z=6.0 * math.sin(ph), x=3.0 * math.sin(ph * 2.0))
        p.rot("tail", x=4.0 * math.sin(ph + 0.4))
        p.move("root", z=0.006 * math.sin(ph * 2.0))
        for n in names:
            p.rot("tibia_" + n, y=2.0 * math.sin(ph + len(n)) * (1 if n.endswith("l") else -1))
    c.clip("idle", 36, idle)

    def attack(t, p):                                                               # rear up on the back legs, front legs and head up, then strike down
        e = math.sin(math.pi * min(t * 1.15, 1.0))
        p.rot("body", x=-16.0 * e)
        p.rot("head", x=-10.0 * e if t < 0.55 else 14.0 * e)
        for n in names[:2]:
            p.rot("femur_" + n, y=-30.0 * e * (1 if n.endswith("l") else -1))
        p.move("root", z=0.08 * e)
    c.clip("attack", 16, attack, False)

    def hit(t, p):
        e = math.sin(math.pi * min(t * 1.4, 1.0))
        p.rot("body", x=6.0 * e, y=5.0 * e)
        p.rot("head", z=10.0 * e)
    c.clip("hit", 10, hit, False)

    def dead(t, p):                                                                 # drops, rolls a little, legs curl in
        e = min(t * 1.25, 1.0)
        e = e * e * (3 - 2 * e)
        p.move("root", z=-0.6 * e * (c.hip_z if hasattr(c, "hip_z") else 0.3))
        p.rot("body", y=24.0 * e)
        for n in names:
            p.rot("femur_" + n, y=-40.0 * e * (1 if n.endswith("l") else -1))
            p.rot("tibia_" + n, y=-60.0 * e * (1 if n.endswith("l") else -1))
        p.rot("head", x=18.0 * e)
    c.clip("dead", 22, dead, False)
    c.clip("jump", 12, lambda t, p: p.rot("body", x=-10.0 * math.sin(math.pi * t)), False)


def hiveling():
    body, dark, glow, bone = (0.34, 0.2, 0.12), (0.17, 0.1, 0.07), (1.0, 0.55, 0.12), (0.9, 0.85, 0.7)
    c = CreatureW135("r135_hiveling")
    c.hip_z = 0.34
    names = ["fl", "fr", "ml", "mr", "rl", "rr"]
    legs = []
    for k, (zz, sp) in enumerate(((0.2, 0.15), (0.0, 0.0), (-0.2, -0.15))):
        for sx, sd in ((-1, "l"), (1, "r")):
            nm = ("f", "m", "r")[k] + sd
            legs.append((nm, (sx * 0.18, zz, 0.36), (sx * 0.44, zz + sp * 0.4, 0.52), (sx * 0.62, zz + sp, 0.0)))
    _hexa_bones(c, 0.36, legs, 0.5)
    c.kind("chitin")
    # thorax and abdomen: layered carapace segments (overlapping shells with a lit top), a soft belly
    for i in range(4):
        y = 0.16 - 0.13 * i
        c.ellipsoid((0, y, 0.37 + 0.01 * i), (0.2 - 0.008 * i, 0.1, 0.13), mul(body, 1.0 + 0.06 * (i % 2)), ["body"] if i < 2 else ["body", "tail"], rot=(-8, 0, 0), tint=(1.35, 0.55), segs=12, rings=6)
    c.kind("skin")
    c.ellipsoid((0, -0.08, 0.3), (0.16, 0.3, 0.09), mul(body, 1.4), ["body"], segs=12, rings=5)
    c.kind("chitin")
    c.ellipsoid((0, -0.42, 0.38), (0.15, 0.2, 0.14), body, ["tail"], rot=(15, 0, 0), tint=(1.3, 0.6), segs=12, rings=6)
    c.cone((0, -0.58, 0.42), (0, -0.82, 0.62), 0.06, dark, ["tail"], segs=6, tip_glow=1.0, color_tip=glow)           # the stinger
    # head: a wedge skull, four glowing eyes, curved mandibles
    c.ellipsoid((0, 0.36, 0.38), (0.13, 0.13, 0.1), dark, ["head"], rot=(10, 0, 0), tint=(1.3, 0.6), segs=12, rings=6)
    c.kind("glow")
    for sx in (-1, 1):
        c.ellipsoid((sx * 0.07, 0.46, 0.42), (0.03, 0.025, 0.028), glow, ["head"], glow=1.0, segs=8, rings=4)
        c.ellipsoid((sx * 0.045, 0.47, 0.38), (0.018, 0.015, 0.016), glow, ["head"], glow=1.0, segs=6, rings=3)
        c.kind("chitin")
        c.tube([(sx * 0.06, 0.46, 0.33), (sx * 0.1, 0.56, 0.3), (sx * 0.05, 0.64, 0.28)], [0.025, 0.018, 0.005], bone, ["head"], segs=5)
        c.kind("glow")
    # dorsal spines (glow tipped)
    c.kind("chitin")
    for k in range(4):
        c.cone((0, 0.12 - 0.15 * k, 0.48), (0, 0.06 - 0.15 * k, 0.72 - 0.03 * k), 0.035, dark, ["body"], segs=5, tip_glow=0.9, color_tip=glow)
    # legs: a jointed femur and tibia with a knee knob and a glowing claw
    for nm, hip, knee, foot in legs:
        c.tube([hip, knee], [0.035, 0.03], dark, ["femur_" + nm], segs=7)
        c.ellipsoid(knee, (0.035, 0.035, 0.035), body, ["femur_" + nm, "tibia_" + nm], segs=8, rings=4)
        c.tube([knee, foot], [0.028, 0.012], dark, ["tibia_" + nm], segs=7, color_end=glow, glow=0.0, glow_end=0.6)
    _hexa_clips(c, names, amp=1.1, lift=22.0, swing=24.0, bob=0.025)
    return c


def crawler():
    dark, steel, red, haz = (0.14, 0.14, 0.17), (0.32, 0.33, 0.38), (1.0, 0.2, 0.2), (0.9, 0.7, 0.1)
    c = CreatureW135("r135_crawler")
    c.hip_z = 1.1
    names = ["fl", "fr", "ml", "mr", "rl", "rr"]
    legs = []
    for k, gz in enumerate((-0.7, 0.0, 0.7)):
        for sx, sd in ((-1, "l"), (1, "r")):
            nm = ("f", "m", "r")[k] + sd
            hip = g2b((sx * 0.8, 1.1, gz))
            knee = g2b((sx * 1.7, 1.85, gz - 0.1))
            foot = g2b((sx * 2.25, 0.0, gz + 0.4))
            legs.append((nm, hip, knee, foot))
    _hexa_bones(c, 1.1, legs, 1.6)
    # hull: an armoured shell of rounded plates, a belly pan, side skirts with hazard trim
    c.kind("paint")
    c.rbox((0, 0.0, 1.12), (1.7, 2.1, 0.62), steel, ["body"], e=0.3)
    c.plate((0, 0.1, 1.45), (1.4, 1.6, 0.14), mul(steel, 1.15), ["body"])
    c.plate((0, -0.75, 1.36), (1.2, 0.5, 0.14), mul(steel, 1.05), ["body", "tail"], rot=(14, 0, 0))
    c.kind("gunmetal")
    c.rbox((0, 0.0, 0.8), (1.3, 1.7, 0.18), dark, ["body"], e=0.2)
    for sx in (-1, 1):
        c.kind("paint")
        c.plate((sx * 0.88, 0.0, 1.08), (0.08, 1.9, 0.36), steel, ["body"])
        c.kind("glow")
        c.box((sx * 0.93, 0.0, 1.16), (0.01, 1.6, 0.03), red, ["body"], glow=0.8)
        c.kind("paint")
        for k in range(5):
            c.box((sx * 0.925, -0.7 + 0.35 * k, 0.94), (0.01, 0.16, 0.05), haz, ["body"])
    # the dorsal vent (the weak point, game (0, 1.95, 0.1)): a housing with louvres and a red-hot core
    c.kind("gunmetal")
    c.rbox((0, -0.1, 1.66), (0.72, 0.72, 0.3), dark, ["body"], e=0.25)
    c.kind("glow")
    c.ellipsoid((0, -0.1, 1.84), (0.28, 0.28, 0.12), red, ["body"], glow=1.0, segs=14, rings=5)
    c.kind("steel")
    for k in range(4):
        c.box((0, -0.34 + 0.16 * k, 1.9), (0.62, 0.03, 0.06), dark, ["body"])
    # the head: a sensor cluster with three red eyes and twin cannons under it
    c.kind("paint")
    c.rbox((0, 0.98, 1.0), (0.9, 0.42, 0.5), steel, ["head", "body"], e=0.3)
    c.kind("glass")
    for sx in (-0.28, 0.0, 0.28):
        c.ring((sx, 1.2, 1.02), 0.09, 0.02, dark, ["head"], rot=(90, 0, 0), segs=12)
        c.kind("glow")
        c.ellipsoid((sx, 1.2, 1.02), (0.075, 0.03, 0.075), red, ["head"], glow=1.0, segs=10, rings=4)
        c.kind("glass")
    for sx in (-1, 1):
        c.kind("gunmetal")
        c.rbox((sx * 0.4, 1.15, 0.92), (0.24, 0.3, 0.22), dark, ["head"], e=0.3)
        c.tube([(sx * 0.4, 1.25, 0.92), (sx * 0.4, 2.2, 0.92)], [0.07, 0.06], dark, ["head"], segs=10)
        c.kind("steel")
        c.ring((sx * 0.4, 1.7, 0.92), 0.08, 0.015, steel, ["head"], rot=(90, 0, 0), segs=10)
        c.kind("glow")
        c.ellipsoid((sx * 0.4, 2.21, 0.92), (0.05, 0.02, 0.05), red, ["head"], glow=1.0, segs=8, rings=3)
    # legs: hip actuator, an armoured femur with a piston, a knee joint, a tapered tibia ending in a glowing claw foot
    for nm, hip, knee, foot in legs:
        sx = 1 if hip[0] > 0 else -1
        c.kind("gunmetal")
        c.ellipsoid(hip, (0.17, 0.17, 0.17), dark, ["body", "femur_" + nm], segs=10, rings=6)
        c.kind("paint")
        c.tube([hip, knee], [0.13, 0.1], steel, ["femur_" + nm], segs=10)
        mid = tuple(hip[i] + (knee[i] - hip[i]) * 0.5 for i in range(3))
        c.plate((mid[0], mid[1], mid[2] + 0.12), (0.5, 0.2, 0.08), mul(steel, 1.12), ["femur_" + nm], rot=(0, sx * -38, 0))
        c.piston((hip[0] + sx * 0.1, hip[1], hip[2] - 0.12), (knee[0] - sx * 0.1, knee[1], knee[2] - 0.15), 0.045, dark, (0.7, 0.72, 0.75), ["femur_" + nm])
        c.kind("gunmetal")
        c.ellipsoid(knee, (0.13, 0.13, 0.13), dark, ["femur_" + nm, "tibia_" + nm], segs=10, rings=6)
        c.kind("paint")
        c.tube([knee, (knee[0] + (foot[0] - knee[0]) * 0.6, knee[1] + (foot[1] - knee[1]) * 0.6, knee[2] + (foot[2] - knee[2]) * 0.6), foot], [0.1, 0.08, 0.04], steel, ["tibia_" + nm], segs=10)
        c.kind("glow")
        c.ellipsoid(foot, (0.06, 0.06, 0.05), red, ["tibia_" + nm], glow=0.6, segs=8, rings=4)
    _hexa_clips(c, names, amp=0.9, lift=16.0, swing=16.0, bob=0.04)
    return c


# ------------------------------------------------------------------------------------------------------------------------------------------------
# the wasp drone: a quad-rotor strafer
# ------------------------------------------------------------------------------------------------------------------------------------------------

def wasp_drone():
    dark, steel, yel, red = (0.12, 0.13, 0.16), (0.4, 0.42, 0.46), (0.95, 0.75, 0.1), (1.0, 0.25, 0.2)
    c = CreatureW135("r135_wasp_drone")
    c.bone("root", (0, 0, 0), (0, 0, 0.1))
    c.bone("body", (0, -0.4, 0.5), (0, 0.4, 0.5), "root")
    rot_pos = []
    for sx, sz, nm in ((-1, -1, "fl"), (1, -1, "fr"), (-1, 1, "rl"), (1, 1, "rr")):
        p = g2b((sx * 0.68, 0.62, sz * 0.7))
        rot_pos.append((nm, p))
        c.bone("rotor_" + nm, p, (p[0], p[1], p[2] + 0.12), "body")
    # the body: a wasp-waisted fuselage of rounded plates with yellow/black bands, a red sensor eye, a stinger gun
    c.kind("paint")
    c.rbox((0, 0.12, 0.5), (0.5, 0.56, 0.3), steel, ["body"], e=0.35)
    c.rbox((0, -0.42, 0.52), (0.36, 0.5, 0.26), steel, ["body"], e=0.4, taper=(0.7, 0.8))
    for k in range(3):
        c.box((0, -0.28 - 0.13 * k, 0.66), (0.3 - 0.04 * k, 0.07, 0.02), yel if k % 2 == 0 else dark, ["body"])
    c.kind("gunmetal")
    c.ellipsoid((0, 0.0, 0.36), (0.18, 0.28, 0.06), dark, ["body"], segs=12, rings=4)
    c.kind("glass")
    c.ellipsoid((0, 0.42, 0.5), (0.13, 0.08, 0.1), (0.1, 0.03, 0.03), ["body"], glow=0.2, segs=12, rings=5)
    c.kind("glow")
    c.ellipsoid((0, 0.49, 0.5), (0.06, 0.03, 0.05), red, ["body"], glow=1.0, segs=10, rings=4)
    c.kind("gunmetal")
    for sx in (-1, 1):                                                              # two chin guns
        c.tube([(sx * 0.14, 0.2, 0.38), (sx * 0.14, 0.9, 0.38)], [0.04, 0.03], dark, ["body"], segs=8)
        c.kind("glow")
        c.ellipsoid((sx * 0.14, 0.91, 0.38), (0.03, 0.015, 0.03), red, ["body"], glow=1.0, segs=6, rings=3)
        c.kind("gunmetal")
    c.cone((0, -0.66, 0.52), (0, -1.0, 0.46), 0.05, dark, ["body"], segs=6, tip_glow=0.9, color_tip=red)
    # arms to the four ducted rotors: the duct ring (glow seam), hub, two blades on the rotor bone
    for nm, p in rot_pos:
        sx = 1 if p[0] > 0 else -1
        c.kind("paint")
        c.tube([(sx * 0.18, p[1] * 0.25, 0.52), (p[0] * 0.75, p[1] * 0.75, p[2] - 0.02), p], [0.035, 0.03, 0.03], dark, ["body"], segs=7)
        c.ring(p, 0.34, 0.035, steel, ["body"], segs=20)
        c.kind("glow")
        c.ring((p[0], p[1], p[2] - 0.02), 0.34, 0.012, red, ["body"], glow=0.8, segs=20)
        c.kind("gunmetal")
        c.ellipsoid(p, (0.05, 0.05, 0.04), dark, ["rotor_" + nm], segs=8, rings=4)
        for a in (0, 90):
            c.box(p, (0.6, 0.05, 0.012), (0.2, 0.2, 0.22), ["rotor_" + nm], rot=(0, 8, a))

    def spin(t, p, rate=4):
        for nm, _ in rot_pos:
            p.rot("rotor_" + nm, z=360.0 * rate * t * (1 if nm in ("fl", "rr") else -1))

    def idle(t, p):
        spin(t, p)
        p.move("root", z=0.03 * math.sin(2 * math.pi * t))
        p.rot("body", y=2.0 * math.sin(2 * math.pi * t))
    c.clip("idle", 24, idle)
    c.clip("walk", 24, lambda t, p: (spin(t, p), p.rot("body", x=8.0, y=4.0 * math.sin(2 * math.pi * t)), p.move("root", z=0.06 * math.sin(2 * math.pi * t))))
    c.clip("run", 24, lambda t, p: (spin(t, p, 5), p.rot("body", x=16.0, y=6.0 * math.sin(2 * math.pi * t)), p.move("root", z=0.05 * math.sin(2 * math.pi * t))))
    c.clip("attack", 12, lambda t, p: (spin(t, p), p.rot("body", x=-10.0 * math.sin(math.pi * t))), False)
    c.clip("hit", 10, lambda t, p: (spin(t, p), p.rot("body", y=18.0 * math.sin(math.pi * t), x=6.0 * math.sin(2 * math.pi * t))), False)

    def dead(t, p):
        e = min(t * 1.2, 1.0)
        spin(t * (1.0 - 0.7 * e), p, 2)
        p.rot("body", y=70.0 * e, x=30.0 * e)
        p.move("root", z=-0.5 * e * e)
    c.clip("dead", 20, dead, False)
    return c


# ------------------------------------------------------------------------------------------------------------------------------------------------
# the auto turret: a tripod, a yaw ring and a twin-gun head with the sensor dome on top
# ------------------------------------------------------------------------------------------------------------------------------------------------

def auto_turret():
    olive, dark, yel = (0.3, 0.33, 0.22), (0.13, 0.14, 0.12), (1.0, 0.85, 0.1)
    c = CreatureW135("r135_auto_turret")
    c.bone("root", (0, 0, 0), (0, 0, 0.1))
    c.bone("yaw", (0, 0, 0.66), (0, 0, 0.9), "root")
    c.bone("head", (0, -0.1, 1.0), (0, 0.4, 1.0), "yaw")
    c.bone("guns", (0, 0.2, 1.0), (0, 0.9, 1.0), "head")
    # tripod: three folding legs with feet pads and a ground anchor
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        top = (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.62)
        knee = (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.42)
        foot = (math.cos(a) * 0.95, math.sin(a) * 0.95, 0.03)
        c.kind("paint")
        c.tube([top, knee], [0.06, 0.05], olive, ["root"], segs=8)
        c.kind("gunmetal")
        c.ellipsoid(knee, (0.06, 0.06, 0.06), dark, ["root"], segs=8, rings=4)
        c.tube([knee, foot], [0.045, 0.035], dark, ["root"], segs=8)
        c.kind("rubber")
        c.ellipsoid(foot, (0.11, 0.11, 0.035), dark, ["root"], segs=10, rings=3)
    c.kind("gunmetal")
    c.tube([(0, 0, 0.3), (0, 0, 0.66)], [0.09, 0.08], dark, ["root"], segs=10)
    c.kind("paint")
    c.rbox((0, 0, 0.7), (0.62, 0.62, 0.16), olive, ["yaw"], e=0.35)
    c.kind("glow")
    c.ring((0, 0, 0.7), 0.3, 0.01, yel, ["yaw"], glow=0.7, segs=20)
    # the head: armoured housing with side ammo box, twin barrels with shrouds, hazard trim, the sensor dome (the weak point, game (0, 1.55, 0))
    c.kind("paint")
    c.rbox((0, 0.02, 1.0), (0.62, 0.72, 0.4), olive, ["head"], e=0.25)
    c.plate((0, 0.36, 1.06), (0.56, 0.06, 0.3), mul(olive, 1.15), ["head"], rot=(-12, 0, 0))
    for k in range(4):
        c.box((-0.21 + 0.14 * k, 0.4, 0.88), (0.07, 0.01, 0.04), yel if k % 2 == 0 else dark, ["head"])
    c.kind("gunmetal")
    c.rbox((0.4, -0.08, 0.95), (0.2, 0.36, 0.28), dark, ["head"], e=0.25)
    c.tube([(0.36, 0.1, 0.9), (0.2, 0.3, 0.95)], [0.02, 0.02], (0.6, 0.5, 0.2), ["head"], segs=5)                    # the ammo belt
    for sx in (-1, 1):
        c.tube([(sx * 0.14, 0.3, 1.0), (sx * 0.14, 0.75, 1.0), (sx * 0.14, 1.4, 1.0)], [0.09, 0.06, 0.05], dark, ["guns"], segs=10)
        c.kind("steel")
        for k in range(3):
            c.ring((sx * 0.14, 0.5 + 0.12 * k, 1.0), 0.07, 0.012, (0.5, 0.52, 0.5), ["guns"], rot=(90, 0, 0), segs=10)
        c.kind("glow")
        c.ring((sx * 0.14, 1.4, 1.0), 0.045, 0.012, yel, ["guns"], rot=(90, 0, 0), glow=0.7, segs=10)
        c.kind("gunmetal")
    c.kind("glass")
    c.ellipsoid((0, 0.0, 1.32), (0.2, 0.2, 0.17), (0.25, 0.22, 0.05), ["head"], glow=0.45, segs=14, rings=7)
    c.kind("steel")
    c.ring((0, 0.0, 1.22), 0.2, 0.025, dark, ["head"], segs=16)
    c.kind("glow")
    c.box((0, 0.38, 1.12), (0.46, 0.02, 0.035), yel, ["head"], glow=0.8)

    c.clip("idle", 60, lambda t, p: p.rot("yaw", z=22.0 * math.sin(2 * math.pi * t)))
    c.clip("walk", 30, lambda t, p: (p.rot("yaw", z=10.0 * math.sin(2 * math.pi * t)), p.rot("head", x=3.0 * math.sin(4 * math.pi * t))))
    c.clip("run", 20, lambda t, p: (p.rot("yaw", z=16.0 * math.sin(2 * math.pi * t)), p.rot("head", x=4.0 * math.sin(4 * math.pi * t))))
    c.clip("attack", 8, lambda t, p: (p.move("guns", y=-0.08 * math.sin(math.pi * t)), p.rot("head", x=-3.0 * math.sin(math.pi * t))), False)
    c.clip("hit", 10, lambda t, p: p.rot("head", x=-8.0 * math.sin(math.pi * t), y=6.0 * math.sin(math.pi * t)), False)

    def dead(t, p):
        e = min(t * 1.3, 1.0)
        e = e * e * (3 - 2 * e)
        p.rot("head", x=34.0 * e, y=12.0 * e)
        p.rot("guns", x=10.0 * e)
        p.rot("yaw", z=25.0 * e)
    c.clip("dead", 18, dead, False)
    return c


# ------------------------------------------------------------------------------------------------------------------------------------------------
# the strider: a reverse-knee walker mech, 4.5 m (its own silhouette: the grid walkers of wave 113 have forward knees and a box torso)
# ------------------------------------------------------------------------------------------------------------------------------------------------

def strider():
    steel, dark, amber, haz = (0.42, 0.46, 0.52), (0.17, 0.19, 0.22), (1.0, 0.5, 0.1), (0.95, 0.75, 0.1)
    c = CreatureW135("r135_strider")
    c.bone("root", (0, 0, 0), (0, 0, 0.1))
    c.bone("hips", (0, 0, 3.0), (0, 0, 3.3), "root")
    c.bone("torso", (0, 0, 3.3), (0, 0.3, 3.9), "hips")
    c.bone("head", (0, 0.4, 3.6), (0, 0.8, 3.6), "torso")
    for sd, sx in (("l", -1), ("r", 1)):
        x = sx * 0.95
        c.bone("thigh_" + sd, (x, 0, 3.0), (x, 0.55, 2.0), "hips")
        c.bone("shin_" + sd, (x, 0.55, 2.0), (x, -0.35, 1.2), "thigh_" + sd)
        c.bone("foot_" + sd, (x, -0.35, 1.2), (x, 0.05, 0.25), "shin_" + sd)
    # hull: a flattened armoured cockpit pod with a layered glacis, side cheeks, a roof with hazard plate and antennae
    c.kind("paint")
    c.rbox((0, 0.05, 3.25), (2.1, 1.3, 0.5), dark, ["hips", "torso"], e=0.25)
    c.rbox((0, 0.1, 3.95), (1.8, 1.5, 0.9), steel, ["torso"], e=0.28, taper=(0.9, 0.85))
    c.plate((0, 0.82, 3.92), (1.5, 0.12, 0.62), mul(steel, 1.12), ["torso"], rot=(-22, 0, 0), taper=(0.8, 1.0))
    c.plate((0, 0.7, 4.38), (1.3, 0.5, 0.08), haz, ["torso"], rot=(-8, 0, 0))
    for sx in (-1, 1):
        c.plate((sx * 0.92, 0.1, 3.9), (0.1, 1.3, 0.7), mul(steel, 0.9), ["torso"])
        c.kind("steel")
        c.tube([(sx * 0.5, -0.4, 4.4), (sx * 0.55, -0.5, 5.1)], [0.02, 0.012], dark, ["torso"], segs=5)
        c.kind("paint")
    c.kind("glow")
    c.box((0, 0.87, 4.02), (1.4, 0.03, 0.08), amber, ["torso"], glow=1.0)                       # the eye strip
    c.kind("glass")
    for sx in (-0.35, 0.35):
        c.ellipsoid((sx, 0.86, 3.85), (0.1, 0.03, 0.08), (0.05, 0.05, 0.08), ["torso"], glow=0.3, segs=8, rings=4)
    # the chin cannon: a mantlet, a long barrel with a muzzle brake
    c.kind("gunmetal")
    c.rbox((0, 0.85, 3.52), (0.9, 0.36, 0.34), dark, ["head", "torso"], e=0.3)
    c.tube([(0, 1.0, 3.5), (0, 1.8, 3.5), (0, 2.3, 3.5)], [0.2, 0.15, 0.13], dark, ["head"], segs=12)
    c.kind("steel")
    c.ring((0, 2.15, 3.5), 0.16, 0.035, steel, ["head"], rot=(90, 0, 0), segs=14)
    c.kind("glow")
    c.ellipsoid((0, 2.31, 3.5), (0.1, 0.03, 0.1), amber, ["head"], glow=1.0, segs=10, rings=3)
    # shoulder missile pods with tube mouths
    for sx in (-1, 1):
        c.kind("paint")
        c.rbox((sx * 1.25, 0.1, 4.3), (0.7, 1.1, 0.55), dark, ["torso"], e=0.25)
        c.plate((sx * 1.25, 0.1, 4.6), (0.66, 1.0, 0.06), steel, ["torso"])
        c.kind("glow")
        for r_ in range(2):
            for cc in range(2):
                c.ellipsoid((sx * (1.1 + 0.3 * cc), 0.66, 4.15 + 0.28 * r_), (0.1, 0.03, 0.1), amber, ["torso"], glow=0.85, segs=8, rings=3)
    # the rear core (the weak point, game (0, 3.1, 1.05)): a reactor drum behind grille bars
    c.kind("gunmetal")
    c.rbox((0, -0.72, 3.25), (1.2, 0.5, 0.9), dark, ["torso", "hips"], e=0.3)
    c.kind("glow")
    c.ellipsoid((0, -0.98, 3.2), (0.58, 0.2, 0.58), amber, ["torso", "hips"], glow=1.0, segs=16, rings=6)
    c.kind("steel")
    for k in range(4):
        c.box((0, -1.17, 2.9 + 0.2 * k), (1.0, 0.05, 0.06), dark, ["torso", "hips"])
    # reverse-knee legs: hip drum, thigh with armour and a piston, the knee pointing forward, a shin back down, an ankle and a three-toed foot
    for sd, sx in (("l", -1), ("r", 1)):
        x = sx * 0.95
        hip, knee, ankle, foot = (x, 0, 3.0), (x, 0.55, 2.0), (x, -0.35, 1.2), (x, 0.05, 0.25)
        c.kind("gunmetal")
        c.ellipsoid(hip, (0.34, 0.34, 0.34), dark, ["hips", "thigh_" + sd], segs=12, rings=6)
        c.kind("paint")
        c.tube([hip, knee], [0.28, 0.22], steel, ["thigh_" + sd], segs=12)
        c.plate((x + sx * 0.18, 0.3, 2.55), (0.12, 0.6, 0.85), mul(steel, 1.12), ["thigh_" + sd], rot=(-28, 0, 0))
        c.piston((x - sx * 0.22, -0.05, 2.85), (x - sx * 0.22, 0.45, 2.1), 0.07, dark, (0.75, 0.77, 0.8), ["thigh_" + sd])
        c.kind("glow")
        c.ring((x + sx * 0.2, 0.0, 3.0), 0.2, 0.02, amber, ["hips"], rot=(0, 90, 0), glow=0.6, segs=14)
        c.kind("gunmetal")
        c.ellipsoid(knee, (0.26, 0.28, 0.26), dark, ["thigh_" + sd, "shin_" + sd], segs=12, rings=6)
        c.kind("paint")
        c.plate((x, 0.78, 2.0), (0.36, 0.12, 0.42), haz, ["thigh_" + sd, "shin_" + sd])
        c.tube([knee, ankle], [0.2, 0.16], steel, ["shin_" + sd], segs=12)
        c.piston((x + sx * 0.18, 0.45, 1.85), (x + sx * 0.18, -0.25, 1.35), 0.06, dark, (0.75, 0.77, 0.8), ["shin_" + sd])
        c.kind("gunmetal")
        c.ellipsoid(ankle, (0.18, 0.18, 0.18), dark, ["shin_" + sd, "foot_" + sd], segs=10, rings=5)
        c.tube([ankle, foot], [0.15, 0.12], dark, ["foot_" + sd], segs=10)
        c.kind("paint")
        for a in (-28, 0, 28):                                                      # three toes and a heel spur
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            c.rbox((x + sa * 0.28, 0.05 + ca * 0.32, 0.1), (0.2, 0.55, 0.18), dark, ["foot_" + sd], rot=(0, 0, -a), e=0.3, taper=(0.7, 0.8))
        c.rbox((x, -0.32, 0.12), (0.22, 0.4, 0.18), dark, ["foot_" + sd], e=0.3)

    def gait(a):
        def fn(t, p):
            ph = 2.0 * math.pi * t
            for sd, off in (("l", 0.0), ("r", math.pi)):
                s_ = math.sin(ph + off)
                up = max(0.0, math.cos(ph + off))
                p.rot("thigh_" + sd, x=a * 22.0 * s_ - a * 10.0 * up)
                p.rot("shin_" + sd, x=a * 26.0 * up)
                p.rot("foot_" + sd, x=-a * 12.0 * s_)
            p.rot("torso", z=a * 3.0 * math.sin(ph), x=2.0 * a)
            p.rot("head", z=-a * 2.0 * math.sin(ph))
            p.move("root", z=-0.1 * a * abs(math.cos(ph)))
        return fn
    c.clip("walk", 32, gait(0.8))
    c.clip("run", 22, gait(1.15))
    c.clip("idle", 48, lambda t, p: (p.rot("torso", z=6.0 * math.sin(2 * math.pi * t)), p.rot("head", x=2.0 * math.sin(4 * math.pi * t)), p.move("root", z=0.01 * math.sin(4 * math.pi * t))))
    c.clip("attack", 14, lambda t, p: (p.rot("torso", x=-6.0 * math.sin(math.pi * t)), p.move("head", y=-0.15 * math.sin(math.pi * t))), False)
    c.clip("hit", 10, lambda t, p: (p.rot("torso", x=-4.0 * math.sin(math.pi * t), y=5.0 * math.sin(math.pi * t))), False)

    def dead(t, p):
        e = min(t * 1.2, 1.0)
        e = e * e * (3 - 2 * e)
        p.rot("thigh_l", x=-50.0 * e)
        p.rot("thigh_r", x=-58.0 * e)
        p.rot("shin_l", x=80.0 * e)
        p.rot("shin_r", x=86.0 * e)
        p.rot("torso", x=22.0 * e, y=8.0 * e)
        p.move("root", z=-1.4 * e)
    c.clip("dead", 26, dead, False)
    c.clip("jump", 14, lambda t, p: p.rot("torso", x=-4.0 * math.sin(math.pi * t)), False)
    return c


# ------------------------------------------------------------------------------------------------------------------------------------------------
# the four titans (bosses): same sizes and weak-point places as RosterKit's
# ------------------------------------------------------------------------------------------------------------------------------------------------

def _mech_clips(c, legs=("l", "r"), amp=1.0, drop=2.0):
    def gait(a):
        def fn(t, p):
            ph = 2.0 * math.pi * t
            for sd, off in (("l", 0.0), ("r", math.pi)):
                s_ = math.sin(ph + off)
                up = max(0.0, math.cos(ph + off))
                p.rot("thigh_" + sd, x=a * 20.0 * s_ + a * 8.0 * up)
                p.rot("shin_" + sd, x=-a * 26.0 * up)
                p.rot("foot_" + sd, x=a * 8.0 * s_)
            p.rot("torso", z=a * 3.0 * math.sin(ph), x=2.0 * a)
            p.move("root", z=-0.12 * a * abs(math.cos(ph)))
        return fn
    c.clip("walk", 40, gait(0.8 * amp))
    c.clip("run", 28, gait(1.1 * amp))
    c.clip("idle", 60, lambda t, p: (p.rot("torso", z=4.0 * math.sin(2 * math.pi * t)), p.rot("head", z=-6.0 * math.sin(2 * math.pi * t)), p.move("root", z=0.02 * math.sin(4 * math.pi * t))))
    c.clip("attack", 20, lambda t, p: (p.rot("torso", x=-5.0 * math.sin(math.pi * t)), p.move("root", y=-0.2 * math.sin(math.pi * t))), False)
    c.clip("hit", 12, lambda t, p: p.rot("torso", x=-3.0 * math.sin(math.pi * t), y=4.0 * math.sin(math.pi * t)), False)

    def dead(t, p):
        e = min(t * 1.15, 1.0)
        e = e * e * (3 - 2 * e)
        p.rot("thigh_l", x=40.0 * e)
        p.rot("thigh_r", x=48.0 * e)
        p.rot("shin_l", x=-80.0 * e)
        p.rot("shin_r", x=-86.0 * e)
        p.rot("torso", x=20.0 * e, y=6.0 * e)
        p.move("root", z=-drop * e)
    c.clip("dead", 30, dead, False)
    c.clip("jump", 16, lambda t, p: p.rot("torso", x=-4.0 * math.sin(math.pi * t)), False)


def mech_colossus():
    steel, dark, amber, haz = (0.4, 0.43, 0.5), (0.16, 0.17, 0.2), (1.0, 0.5, 0.1), (0.95, 0.75, 0.1)
    c = CreatureW135("r135_mech_colossus")
    c.bone("root", (0, 0, 0), (0, 0, 0.1))
    c.bone("hips", (0, 0, 5.0), (0, 0, 5.6), "root")
    c.bone("torso", (0, 0, 5.6), (0, 0, 7.6), "hips")
    c.bone("head", (0, 0.4, 8.2), (0, 0.9, 8.2), "torso")
    for sd, sx in (("l", -1), ("r", 1)):
        x = sx * 1.9
        c.bone("thigh_" + sd, (x, 0, 5.0), (x, 0.5, 3.0), "hips")
        c.bone("shin_" + sd, (x, 0.5, 3.0), (x, 0.0, 0.6), "thigh_" + sd)
        c.bone("foot_" + sd, (x, 0.0, 0.6), (x, 0.6, 0.2), "shin_" + sd)
    # pelvis and torso: a heavy armoured chest with a layered glacis, a recessed belly, a visor head
    c.kind("paint")
    c.rbox((0, 0, 5.4), (3.8, 2.6, 0.9), dark, ["hips"], e=0.25)
    c.rbox((0, 0, 6.9), (4.2, 3.0, 2.4), steel, ["torso"], e=0.22, taper=(0.92, 0.9))
    c.plate((0, 1.56, 7.0), (3.2, 0.2, 1.5), mul(steel, 1.12), ["torso"], rot=(-12, 0, 0), taper=(0.85, 1.0))
    c.plate((0, 1.55, 6.0), (2.6, 0.16, 0.5), haz, ["torso"])
    for k in range(4):
        c.box((-1.1 + 0.73 * k, 1.64, 6.0), (0.32, 0.03, 0.42), dark, ["torso"])
    for sx in (-1, 1):
        c.plate((sx * 2.15, 0, 6.9), (0.2, 2.6, 2.0), mul(steel, 0.92), ["torso"])
    c.rbox((0, 0.7, 8.7), (1.7, 1.5, 1.0), steel, ["head"], e=0.25, taper=(0.85, 0.85))
    c.kind("glow")
    c.box((0, 1.47, 8.8), (1.4, 0.05, 0.3), amber, ["head"], glow=1.0)
    c.kind("steel")
    c.tube([(0.6, 0.2, 9.2), (0.65, 0.1, 10.4)], [0.05, 0.03], dark, ["head"], segs=6)
    # the rotary gatling on the left shoulder (six barrels round a drum), the missile rack on the right
    c.kind("gunmetal")
    c.rbox((-2.9, 0.3, 7.2), (1.4, 1.8, 1.4), dark, ["torso"], e=0.3)
    c.tube([(-3.0, 1.2, 7.2), (-3.0, 1.6, 7.2)], [0.55, 0.55], dark, ["torso"], segs=14)
    for k in range(6):
        a = 2 * math.pi * k / 6
        c.tube([(-3.0 + math.cos(a) * 0.32, 1.6, 7.2 + math.sin(a) * 0.32), (-3.0 + math.cos(a) * 0.32, 4.6, 7.2 + math.sin(a) * 0.32)], [0.13, 0.11], dark, ["torso"], segs=8)
    c.kind("steel")
    c.ring((-3.0, 3.0, 7.2), 0.5, 0.06, steel, ["torso"], rot=(90, 0, 0), segs=16)
    c.ring((-3.0, 4.4, 7.2), 0.5, 0.06, steel, ["torso"], rot=(90, 0, 0), segs=16)
    c.kind("glow")
    c.ring((-3.0, 4.62, 7.2), 0.45, 0.04, amber, ["torso"], rot=(90, 0, 0), glow=0.8, segs=16)
    c.kind("paint")
    c.rbox((3.0, 0.4, 7.8), (1.5, 2.2, 1.2), dark, ["torso"], e=0.25)
    c.plate((3.0, 0.4, 8.45), (1.4, 2.0, 0.1), steel, ["torso"])
    c.kind("glow")
    for r_ in range(2):
        for cc in range(3):
            c.ring((2.6 + 0.4 * cc, 1.52, 7.5 + 0.5 * r_), 0.15, 0.03, amber, ["torso"], rot=(90, 0, 0), glow=0.85, segs=10)
    # the reactor on the back (the weak point, game (0, 6.6, 2.2)) behind grille bars, two exhaust stacks
    c.kind("gunmetal")
    c.rbox((0, -1.6, 6.7), (2.2, 0.7, 2.0), dark, ["torso"], e=0.3)
    c.kind("glow")
    c.ellipsoid((0, -1.95, 6.7), (1.15, 0.4, 1.15), amber, ["torso"], glow=1.0, segs=18, rings=7)
    c.kind("steel")
    for k in range(4):
        c.box((0, -2.32, 6.0 + 0.45 * k), (1.9, 0.1, 0.14), dark, ["torso"])
    for sx in (-1, 1):
        c.tube([(sx * 1.4, -1.3, 7.6), (sx * 1.4, -1.4, 9.4)], [0.25, 0.22], dark, ["torso"], segs=12)
        c.kind("glow")
        c.ring((sx * 1.4, -1.4, 9.4), 0.2, 0.04, amber, ["torso"], glow=0.6, segs=12)
        c.kind("steel")
    # legs: a hip drum, an armoured thigh with pistons, the glowing KNEE joint (weak, game (+-1.9, 3.0, -0.5)), a shin with a hazard plate, a broad foot
    for sd, sx in (("l", -1), ("r", 1)):
        x = sx * 1.9
        c.kind("gunmetal")
        c.ellipsoid((x, 0, 5.0), (0.8, 0.8, 0.8), dark, ["hips", "thigh_" + sd], segs=14, rings=7)
        c.kind("paint")
        c.rbox((x, 0.1, 4.2), (1.5, 1.6, 2.0), steel, ["thigh_" + sd], e=0.25)
        c.piston((x - sx * 0.85, -0.3, 4.9), (x - sx * 0.7, 0.4, 3.3), 0.14, dark, (0.75, 0.77, 0.8), ["thigh_" + sd])
        c.kind("glow")
        c.ellipsoid((x, 0.5, 3.0), (0.9, 0.7, 0.9), amber, ["thigh_" + sd, "shin_" + sd], glow=0.55, segs=16, rings=8)
        c.kind("steel")
        c.ring((x, 0.5, 3.0), 0.9, 0.12, dark, ["thigh_" + sd, "shin_" + sd], rot=(0, 90, 0), segs=18)
        c.kind("paint")
        c.rbox((x, -0.1, 1.6), (1.2, 1.3, 2.6), dark, ["shin_" + sd], e=0.22)
        c.plate((x, 0.6, 1.9), (0.9, 0.16, 1.6), steel, ["shin_" + sd], rot=(-6, 0, 0))
        c.plate((x, 0.7, 1.9), (0.8, 0.05, 0.3), haz, ["shin_" + sd])
        c.rbox((x, 0.5, 0.25), (1.9, 2.8, 0.5), steel, ["foot_" + sd], e=0.25, taper=(0.9, 0.85))
        c.kind("rubber")
        c.rbox((x, 0.5, 0.06), (1.95, 2.85, 0.12), (0.08, 0.08, 0.09), ["foot_" + sd], e=0.3)
    _mech_clips(c, amp=0.9, drop=2.6)
    return c


def air_gunship():
    steel, dark, org = (0.28, 0.3, 0.34), (0.12, 0.13, 0.15), (1.0, 0.4, 0.15)
    c = CreatureW135("r135_air_gunship")
    c.bone("root", (0, 0, 0), (0, 0, 0.3))
    c.bone("body", (0, -2.0, 0), (0, 2.0, 0), "root")
    c.bone("rotor", (0, 0, 1.6), (0, 0, 2.2), "body")
    c.bone("tail_rotor", (0.35, -6.5, 1.1), (0.6, -6.5, 1.1), "body")
    # fuselage: a long armoured hull, a stepped two-seat canopy, the tail boom with a fin and a stabiliser
    c.kind("paint")
    c.rbox((0, 0.2, 0), (2.4, 6.2, 2.3), steel, ["body"], e=0.4, taper=(1.0, 1.0))
    c.rbox((0, 2.6, -0.3), (1.6, 2.2, 1.6), steel, ["body"], e=0.45)
    c.plate((0, 0.0, 1.18), (1.6, 4.0, 0.14), mul(steel, 1.15), ["body"])
    c.kind("glass")
    c.ellipsoid((0, 2.2, 0.45), (0.9, 1.3, 0.7), (0.06, 0.08, 0.1), ["body"], glow=0.15, segs=16, rings=8)
    c.kind("steel")
    c.ring((0, 2.05, 0.65), 0.75, 0.05, dark, ["body"], rot=(70, 0, 0), segs=16)
    c.kind("paint")
    c.tube([(0, -2.5, 0.3), (0, -4.8, 0.7), (0, -6.8, 1.0)], [0.6, 0.4, 0.22], steel, ["body"], segs=14)
    c.plate((0, -6.6, 1.6), (0.14, 1.1, 1.5), dark, ["body"], rot=(-15, 0, 0), taper=(1.0, 0.6))
    c.plate((0, -6.0, 1.0), (2.2, 0.6, 0.1), dark, ["body"], taper=(0.7, 1.0))
    # the tail rotor (the weak point, game (0, 1.1, 6.4)): a duct and blades on its own bone
    c.kind("steel")
    c.ring((0.35, -6.5, 1.1), 0.75, 0.07, dark, ["body"], rot=(0, 90, 0), segs=18)
    c.kind("glow")
    c.ring((0.37, -6.5, 1.1), 0.68, 0.025, org, ["body"], rot=(0, 90, 0), glow=0.7, segs=18)
    c.kind("gunmetal")
    for a in (0, 60, 120):
        c.box((0.4, -6.5, 1.1), (0.03, 1.3, 0.12), (0.2, 0.2, 0.22), ["tail_rotor"], rot=(a, 0, 0))
    # the main rotor: mast, hub, four blades
    c.kind("gunmetal")
    c.tube([(0, 0, 1.15), (0, 0, 1.9)], [0.3, 0.22], dark, ["body"], segs=12)
    c.ellipsoid((0, 0, 1.95), (0.42, 0.42, 0.2), dark, ["rotor"], segs=14, rings=5)
    for a in (0, 90, 180, 270):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        c.box((ca * 2.7, sa * 2.7, 1.98), (5.0, 0.4, 0.06), (0.18, 0.18, 0.2), ["rotor"], rot=(0, 0, a))
        c.kind("glow")
        c.box((ca * 5.1, sa * 5.1, 1.99), (0.3, 0.42, 0.07), org, ["rotor"], rot=(0, 0, a), glow=0.6)
        c.kind("gunmetal")
    # stub wings with rocket pods, the two ENGINE pods (weak, game (+-1.7, 0.9, 0.9)) with glowing exhausts
    for sx in (-1, 1):
        c.kind("paint")
        c.plate((sx * 2.2, 0.2, 0.15), (2.0, 1.1, 0.16), dark, ["body"], taper=(1.0, 0.8))
        for k in range(2):
            xx = sx * (1.8 + 0.6 * k)
            c.kind("gunmetal")
            c.tube([(xx, -0.1, -0.1), (xx, 0.9, -0.1), (xx, 1.6, -0.1)], [0.16, 0.15, 0.12], dark, ["body"], segs=10)
            c.kind("glow")
            c.ellipsoid((xx, 1.62, -0.1), (0.1, 0.03, 0.1), org, ["body"], glow=0.8, segs=8, rings=3)
        c.kind("paint")
        c.rbox((sx * 1.7, -0.9, 0.9), (1.3, 2.6, 1.3), dark, ["body"], e=0.45)
        c.kind("steel")
        c.ring((sx * 1.7, 0.35, 0.9), 0.55, 0.07, steel, ["body"], rot=(90, 0, 0), segs=16)
        c.kind("glow")
        c.tube([(sx * 1.7, -2.1, 0.9), (sx * 1.7, -2.9, 0.9)], [0.55, 0.3], org, ["body"], segs=14, glow=0.9)
    # the chin gatling under the nose
    c.kind("gunmetal")
    c.ellipsoid((0, 2.6, -1.0), (0.35, 0.35, 0.3), dark, ["body"], segs=12, rings=6)
    for k in range(4):
        a = 2 * math.pi * k / 4
        c.tube([(math.cos(a) * 0.1, 2.8, -1.1 + math.sin(a) * 0.1), (math.cos(a) * 0.1, 4.6, -1.1 + math.sin(a) * 0.1)], [0.05, 0.045], dark, ["body"], segs=6)
    c.kind("glow")
    c.ring((0, 4.6, -1.1), 0.16, 0.03, org, ["body"], rot=(90, 0, 0), glow=0.8, segs=10)

    def spin(t, p, k=1.0):
        p.rot("rotor", z=360.0 * 3 * t * k)
        p.rot("tail_rotor", x=360.0 * 6 * t * k)
    c.clip("idle", 30, lambda t, p: (spin(t, p), p.move("root", z=0.15 * math.sin(2 * math.pi * t))))
    c.clip("walk", 30, lambda t, p: (spin(t, p), p.rot("body", x=-6.0, y=3.0 * math.sin(2 * math.pi * t)), p.move("root", z=0.25 * math.sin(2 * math.pi * t))))
    c.clip("run", 30, lambda t, p: (spin(t, p), p.rot("body", x=-12.0, y=5.0 * math.sin(2 * math.pi * t)), p.move("root", z=0.2 * math.sin(2 * math.pi * t))))
    c.clip("attack", 20, lambda t, p: (spin(t, p), p.rot("body", x=4.0 * math.sin(math.pi * t))), False)
    c.clip("hit", 12, lambda t, p: (spin(t, p), p.rot("body", y=8.0 * math.sin(math.pi * t))), False)
    c.clip("dead", 30, lambda t, p: (spin(t, p, 1.0 - 0.6 * t), p.rot("body", y=40.0 * t, x=20.0 * t)), False)
    return c


def _mountain_titan_w135():
    rock, dark, moss, cy = (0.7, 0.66, 0.6), (0.42, 0.4, 0.4), (0.42, 0.56, 0.3), (0.4, 0.95, 1.0)
    c = _biped("r135_mountain_titan", {"skin": mul(rock, 0.8), "skin2": rock, "dark": (0.26, 0.25, 0.26), "plate": rock, "armor": rock, "glow": cy, "hunch": 0.1,
                                        "head": (0.19, 0.2, 0.17), "head_lift": -0.04, "eyes": 2, "plates": 0, "spines": 0, "tail": False, "fist": 0.13, "arm_r": 0.1, "leg_r": 0.15,
                                        "shoulder": 0.34, "stance": 0.26, "chest_w": 1.6, "angular": True, "pauldrons": True, "knees": True, "s": (5.2, 4.6, 5.6), "rs": 3.6, "amp": 0.6,
                                        "lean": 6.0, "skin_tris": 2400})
    # boulders of rock armour over the shoulders, chest, back and thighs (rounded slabs, moss on the tops)
    c.kind("skin")
    for (cx, cyy, cz, sx_, sy_, sz_, b) in ((0, 0.1, 6.2, 3.6, 2.6, 2.2, "chest"), (0, -1.0, 7.0, 3.2, 1.6, 2.4, "chest"), (0, 0.6, 4.6, 2.6, 1.8, 1.4, "spine"),
                                            (-2.2, 0.3, 7.9, 1.9, 2.0, 1.4, "chest"), (2.2, 0.3, 7.9, 1.9, 2.0, 1.4, "chest")):
        c.rbox((cx, cyy, cz), (sx_, sy_, sz_), rock, [b], rot=(8, 4, 0), e=0.3, segs=10, rings=6)
        c.rbox((cx + 0.2, cyy - 0.1, cz + sz_ * 0.45), (sx_ * 0.7, sy_ * 0.7, sz_ * 0.22), moss, [b], rot=(-6, 3, 0), e=0.4, segs=10, rings=5)
        c.rbox((cx - sx_ * 0.3, cyy + sy_ * 0.35, cz - sz_ * 0.3), (sx_ * 0.45, sy_ * 0.4, sz_ * 0.5), mul(rock, 0.85), [b], rot=(14, -10, 20), e=0.25, segs=8, rings=5)
    for sd, sx in (("l", -1), ("r", 1)):
        c.rbox((sx * 1.45, 0.4, 3.4), (1.5, 1.6, 1.6), rock, ["thigh_" + sd], e=0.3, segs=10, rings=6)
        c.rbox((sx * 1.45, 0.3, 1.2), (1.3, 1.4, 1.4), mul(rock, 0.9), ["shin_" + sd], rot=(0, 0, 15), e=0.3, segs=10, rings=6)
    # the glowing chest core and the cracks across it
    c.kind("glow")
    c.ellipsoid((0, 1.75, 5.9), (0.7, 0.2, 0.9), cy, ["chest"], glow=0.9, segs=14, rings=6)
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.3
        c.tube([(math.cos(a) * 0.3, 1.7, 6.5), (math.cos(a) * 1.0, 1.82, 5.9), (math.cos(a) * 1.5, 1.5, 5.2)], [0.06, 0.07, 0.05], cy, ["chest"], segs=5, glow=0.8)
    # the three crystals (weak, game (-1.9, 8.2, 1.7), (1.9, 8.2, 1.7), (0, 6.0, 2.5)): clustered prisms
    for (gx, gy, gz) in ((-1.9, 8.2, 1.7), (1.9, 8.2, 1.7), (0.0, 6.0, 2.5)):
        b = g2b((gx, gy, gz))
        c.kind("glass")
        c.cone((b[0], b[1], b[2] - 0.9), (b[0], b[1] - 0.4, b[2] + 1.1), 0.62, mul(cy, 0.6), ["chest"], segs=6, glow=0.35, tip_glow=0.9)
        c.cone((b[0] + 0.3, b[1], b[2] - 0.7), (b[0] + 0.9, b[1] - 0.6, b[2] + 0.6), 0.34, mul(cy, 0.6), ["chest"], segs=6, glow=0.3, tip_glow=0.8)
        c.cone((b[0] - 0.3, b[1] + 0.1, b[2] - 0.6), (b[0] - 0.8, b[1] - 0.3, b[2] + 0.4), 0.28, mul(cy, 0.6), ["chest"], segs=6, glow=0.3, tip_glow=0.8)
    c.kind("skin")
    for k in range(5):
        c.cone((-1.4 + 0.7 * k, -1.4, 7.3), (-1.6 + 0.8 * k, -2.3, 8.4), 0.38, dark, ["chest"], segs=6)
    return c


def mountain_titan():
    """w136-leftovers (critic w135: "smooth blobs and plain grey tubes for legs", B-): a second pass. The titan is a walking crag of FACETED stone: sharp-bevelled slabs (superellipsoid
    e 0.08-0.14 instead of 0.3 pillows) stacked in strata with dark crevices between them, a split brow over two glowing eye slits, rock fists of knuckle blocks, legs of stacked
    pillars with a knee boulder, glowing cracks running from the chest core, saturated crystal clusters (they read white before). Same size, crystals at the same weak points."""
    if os.environ.get("W136_OLD") == "1":
        return _mountain_titan_w135()
    rock, rock2, dark, moss, cy = (0.56, 0.52, 0.47), (0.66, 0.6, 0.53), (0.16, 0.15, 0.15), (0.34, 0.46, 0.24), (0.25, 0.85, 1.0)
    c = _biped("r135_mountain_titan", {"skin": (0.3, 0.28, 0.27), "skin2": (0.36, 0.33, 0.31), "dark": dark, "plate": rock, "armor": rock, "glow": cy, "hunch": 0.12,
                                        "head": (0.17, 0.18, 0.15), "head_lift": -0.06, "eyes": 2, "plates": 0, "spines": 0, "tail": False, "fist": 0.0, "arm_r": 0.1, "leg_r": 0.15,
                                        "shoulder": 0.34, "stance": 0.26, "chest_w": 1.6, "angular": True, "pauldrons": False, "knees": False, "s": (5.2, 4.6, 5.6), "rs": 3.6, "amp": 0.6,
                                        "lean": 6.0, "skin_tris": 2000})
    import random
    rnd = random.Random(136)

    def slab(cen, size, col, bones, rot=(0, 0, 0), e=None):
        c.kind("skin")
        c.rbox(cen, size, col, bones, rot=rot, e=e if e is not None else rnd.uniform(0.08, 0.14), segs=8, rings=6)

    def jitter(a):
        return a + rnd.uniform(-9.0, 9.0)
    # the torso: strata of slabs round a dark core block (the crevices read as depth)
    slab((0, 0.0, 6.1), (3.3, 2.4, 3.2), dark, ["chest", "spine"], e=0.2)
    for (cx, cyy, cz, sx_, sy_, sz_, b) in ((-0.9, 0.55, 6.9, 1.7, 1.2, 1.1, "chest"), (0.9, 0.6, 6.85, 1.6, 1.1, 1.0, "chest"), (-1.0, 0.75, 5.7, 1.4, 1.0, 1.1, "chest"),
                                            (1.05, 0.7, 5.75, 1.5, 1.0, 1.0, "chest"), (0.0, 0.8, 4.7, 2.2, 1.1, 0.9, "spine"), (0.0, -0.9, 7.2, 3.0, 1.2, 1.5, "chest"),
                                            (-1.2, -0.8, 5.8, 1.3, 1.1, 1.6, "chest"), (1.2, -0.8, 5.9, 1.3, 1.1, 1.5, "chest"), (0.0, -0.6, 4.6, 2.2, 1.0, 1.0, "spine"),
                                            (0.0, 0.1, 4.2, 2.6, 1.8, 0.8, "hips")):
        slab((cx, cyy, cz), (sx_, sy_, sz_), rock if rnd.random() < 0.5 else rock2, [b], rot=(jitter(0), jitter(0), jitter(0)))
    # shoulder crags: tall angled blocks with moss caps and smaller shards
    for sx in (-1, 1):
        sd = "l" if sx < 0 else "r"
        slab((sx * 2.25, 0.2, 7.7), (1.6, 1.8, 1.5), rock2, ["chest", "arm_" + sd], rot=(jitter(4), jitter(0), sx * 14))
        slab((sx * 2.45, -0.1, 8.55), (1.0, 1.1, 0.9), rock, ["chest", "arm_" + sd], rot=(jitter(10), jitter(6), sx * 30))
        c.kind("skin")
        c.rbox((sx * 2.2, 0.2, 8.5), (1.2, 1.3, 0.22), moss, ["chest", "arm_" + sd], rot=(jitter(0), jitter(0), sx * 10), e=0.3, segs=8, rings=4)
        for k in range(3):
            c.cone((sx * (1.6 + 0.4 * k), -0.6, 8.2 - 0.2 * k), (sx * (1.9 + 0.55 * k), -1.3, 9.4 - 0.25 * k), 0.34 - 0.06 * k, dark, ["chest"], segs=5)
        # the arm: upper arm and forearm blocks along the bones, a fist of four knuckle blocks
        a0 = c.bones["arm_" + sd]["head"]
        a1 = c.bones["fore_" + sd]["head"]
        a2 = c.bones["fore_" + sd]["tail"]
        for t in (0.3, 0.75):
            q = a0.lerp(a1, t)
            slab((q.x, q.y, q.z), (1.0, 1.0, 1.25), rock if t < 0.5 else rock2, ["arm_" + sd], rot=(jitter(0), jitter(0), jitter(0)))
        for t in (0.3, 0.7):
            q = a1.lerp(a2, t)
            slab((q.x, q.y, q.z), (0.95, 0.95, 1.15), rock2 if t < 0.5 else rock, ["fore_" + sd], rot=(jitter(0), jitter(0), jitter(0)))
        slab((a2.x, a2.y + 0.1, a2.z - 0.2), (1.3, 1.25, 1.1), rock, ["fore_" + sd], e=0.12)
        for k in range(4):
            slab((a2.x + (k - 1.5) * 0.3, a2.y + 0.75, a2.z - 0.35), (0.3, 0.42, 0.5), rock2, ["fore_" + sd], e=0.14)
        # the legs: two stacked pillars a leg and a knee boulder, a broad foot slab
        t0 = c.bones["thigh_" + sd]["head"]
        t1 = c.bones["shin_" + sd]["head"]
        t2 = c.bones["foot_" + sd]["head"]
        q = t0.lerp(t1, 0.5)
        slab((q.x, q.y, q.z), (1.45, 1.4, 1.9), rock, ["thigh_" + sd], rot=(jitter(0), jitter(0), jitter(0)))
        slab((t1.x, t1.y + 0.4, t1.z), (1.1, 0.9, 1.0), rock2, ["thigh_" + sd, "shin_" + sd], rot=(jitter(10), jitter(0), jitter(0)))
        q = t1.lerp(t2, 0.5)
        slab((q.x, q.y, q.z), (1.25, 1.2, 1.6), rock2, ["shin_" + sd], rot=(jitter(0), jitter(0), jitter(0)))
        slab((t2.x, t2.y + 0.35, 0.3), (1.4, 1.9, 0.6), rock, ["foot_" + sd], e=0.12)
    # the head: a heavy split brow over two glowing eye slits, a jaw slab, a crest of shards
    hd = c.bones["head"]["head"]
    slab((hd.x, hd.y + 0.5, hd.z + 0.55), (1.3, 1.25, 1.0), rock, ["head"], e=0.12)
    for sx in (-1, 1):
        slab((hd.x + sx * 0.36, hd.y + 1.0, hd.z + 0.95), (0.62, 0.5, 0.32), rock2, ["head"], rot=(-12, 0, sx * 12), e=0.1)
        c.kind("glow")
        c.box((hd.x + sx * 0.33, hd.y + 1.15, hd.z + 0.7), (0.36, 0.06, 0.08), cy, ["head"], rot=(0, 0, sx * 10), glow=1.0)
    slab((hd.x, hd.y + 0.8, hd.z + 0.05), (1.0, 0.8, 0.45), dark, ["head", "jaw"], e=0.14)
    for k in range(4):
        c.kind("skin")
        c.cone((hd.x - 0.45 + 0.3 * k, hd.y + 0.2, hd.z + 1.0), (hd.x - 0.5 + 0.33 * k, hd.y - 0.2, hd.z + 1.75 + 0.15 * (k % 2)), 0.2, rock2, ["head"], segs=5)
    # the chest core with glowing cracks running out through the crevices
    c.kind("glow")
    c.ellipsoid((0, 1.25, 6.0), (0.62, 0.14, 0.8), cy, ["chest"], glow=1.0, segs=14, rings=6)
    for k in range(7):
        a = 2 * math.pi * k / 7 + 0.4
        p0 = (math.cos(a) * 0.4, 1.28, 6.0 + math.sin(a) * 0.5)
        p1 = (math.cos(a) * 1.0, 1.2, 6.0 + math.sin(a) * 1.1)
        p2 = (math.cos(a + 0.3) * 1.5, 1.0, 6.0 + math.sin(a + 0.3) * 1.5)
        c.tube([p0, p1, p2], [0.07, 0.06, 0.035], cy, ["chest"], segs=5, glow=0.9)
    # the three crystals (weak, game (-1.9, 8.2, 1.7), (1.9, 8.2, 1.7), (0, 6.0, 2.5)): saturated cyan clusters, dark-rooted
    for (gx, gy, gz) in ((-1.9, 8.2, 1.7), (1.9, 8.2, 1.7), (0.0, 6.0, 2.5)):
        b = g2b((gx, gy, gz))
        c.kind("glass")
        c.cone((b[0], b[1], b[2] - 0.9), (b[0], b[1] - 0.4, b[2] + 1.1), 0.62, (0.05, 0.4, 0.55), ["chest"], segs=6, glow=0.55, tip_glow=1.0, color_tip=cy)
        c.cone((b[0] + 0.3, b[1], b[2] - 0.7), (b[0] + 0.9, b[1] - 0.6, b[2] + 0.6), 0.34, (0.05, 0.4, 0.55), ["chest"], segs=6, glow=0.5, tip_glow=1.0, color_tip=cy)
        c.cone((b[0] - 0.3, b[1] + 0.1, b[2] - 0.6), (b[0] - 0.8, b[1] - 0.3, b[2] + 0.4), 0.28, (0.05, 0.4, 0.55), ["chest"], segs=6, glow=0.5, tip_glow=1.0, color_tip=cy)
        slab((b[0], b[1] + 0.1, b[2] - 0.95), (1.0, 0.8, 0.4), dark, ["chest"], e=0.14)
    return c


def sea_leviathan():
    body, dark, tl, bone = (0.1, 0.2, 0.34), (0.05, 0.1, 0.2), (0.3, 1.0, 0.85), (0.9, 0.9, 0.8)
    c = CreatureW135("r135_sea_leviathan")
    n = 14
    path, radii = [], []
    for k in range(n + 1):
        t = k / n
        sm = max(0.0, min(1.0, (t - 0.75) / 0.25))
        sm = sm * sm * (3 - 2 * sm)
        gp = (0.5 * math.sin(t * 4.0) * (1.0 - t), t * 8.8, -2.6 * t * t - 1.8 * sm)
        path.append(g2b(gp))
        radii.append(1.5 * (1.0 - 0.45 * t) + 0.12)
    c.bone("root", (0, 0, 0), (0, 0, 0.3))
    names = []
    for i in range(6):
        a, b = path[int(i * n / 6)], path[int((i + 1) * n / 6)]
        nm = "neck%d" % i
        c.bone(nm, a, b, names[-1] if names else "root")
        names.append(nm)
    head = g2b((0.0, 8.9, -4.8))
    c.bone("head", path[-1], (head[0], head[1] + 1.2, head[2]), names[-1])
    c.bone("jaw", (head[0], head[1] - 0.3, head[2] - 0.3), (head[0], head[1] + 1.2, head[2] - 0.6), "head")
    # the neck: one continuous skin with a lit back and a pale belly, bands of darker scales
    nodes = [(p, (r, r)) for p, r in zip(path, radii)]
    edges = [(i, i + 1) for i in range(n)]

    def paint(p, nrm):
        belly = max(0.0, nrm.y) * 0.6
        band = 0.85 + 0.15 * math.sin(p.z * 3.0)
        return (body[0] * band + belly * 0.25, body[1] * band + belly * 0.3, body[2] * band + belly * 0.3)

    def glow(p, nrm):
        return 0.4 if (nrm.y < -0.6 and int(p.z * 2.0) % 3 == 0) else 0.0
    c.add_skin(nodes, edges, paint, names, subdiv=2, target_tris=2600, glow_fn=glow)
    c.kind("chitin")
    c.ellipsoid(g2b((0.0, 0.3, 1.6)), (2.7, 3.8, 1.2), body, ["root", "neck0"], tint=(1.25, 0.6), segs=18, rings=8)
    # the head: a long armoured skull, a brow, a jaw with teeth, glowing eyes, frills
    c.ellipsoid(head, (0.95, 1.6, 0.75), body, ["head"], tint=(1.3, 0.6), segs=16, rings=8)
    c.ellipsoid((head[0], head[1] + 0.3, head[2] + 0.45), (0.85, 1.2, 0.3), dark, ["head"], rot=(-6, 0, 0), segs=14, rings=5)
    c.ellipsoid((head[0], head[1] + 0.4, head[2] - 0.5), (0.7, 1.3, 0.22), dark, ["jaw"], segs=14, rings=5)
    for sx in (-1, 1):
        c.kind("glow")
        c.ellipsoid((head[0] + sx * 0.6, head[1] + 0.8, head[2] + 0.35), (0.18, 0.12, 0.18), tl, ["head"], glow=1.0, segs=10, rings=5)
        c.kind("chitin")
        for k in range(4):
            c.cone((head[0] + sx * 0.5, head[1] + 0.4 + 0.4 * k, head[2] - 0.55), (head[0] + sx * 0.45, head[1] + 0.5 + 0.4 * k, head[2] - 1.0), 0.1, bone, ["jaw"], segs=5)
        c.cone((head[0] + sx * 0.7, head[1] - 0.6, head[2] + 0.3), (head[0] + sx * 1.6, head[1] - 1.4, head[2] + 0.9), 0.22, dark, ["head"], segs=6, tip_glow=0.6, color_tip=tl)
    # dorsal crest along the back of the neck
    for k in range(2, n):
        p = path[k]
        bn = names[min(5, int(k * 6 / n))]
        c.cone((p[0], p[1] - radii[k] * 0.8, p[2]), (p[0], p[1] - radii[k] * 0.8 - 1.1, p[2] + 0.5), radii[k] * 0.25, dark, [bn], segs=5, tip_glow=0.7, color_tip=tl)
    # the gills (weak, game (+-1.0, 4.95, -0.95)): three glowing slits a side
    c.kind("glow")
    for sx in (-1, 1):
        for k in range(3):
            c.ellipsoid(g2b((sx * 1.0, 4.6 + 0.35 * k, -0.95)), (0.1, 0.3, 0.09), tl, ["neck2", "neck3"], rot=(0, 0, sx * 28), glow=0.95, segs=8, rings=4)

    def sway(a, rate):
        def fn(t, p):
            ph = 2 * math.pi * t * rate
            for i, nm in enumerate(names):
                p.rot(nm, z=a * 4.0 * math.sin(ph + i * 0.6), x=a * 2.0 * math.sin(ph * 0.5 + i * 0.4))
            p.rot("head", x=a * 4.0 * math.sin(ph + 2.0))
            p.rot("jaw", x=-3.0 - 3.0 * math.sin(ph))
        return fn
    c.clip("idle", 60, sway(1.0, 1))
    c.clip("walk", 40, sway(1.6, 1))
    c.clip("run", 30, sway(2.2, 1))

    def attack(t, p):
        e = math.sin(math.pi * min(t * 1.1, 1.0))
        for i, nm in enumerate(names):
            p.rot(nm, x=(-6.0 if t < 0.4 else 10.0) * e * (i + 1) / 6)
        p.rot("jaw", x=-30.0 * e)
    c.clip("attack", 24, attack, False)
    c.clip("hit", 12, lambda t, p: (p.rot("neck4", z=8.0 * math.sin(math.pi * t)), p.rot("jaw", x=-15.0 * math.sin(math.pi * t))), False)

    def dead(t, p):
        e = min(t * 1.1, 1.0)
        for i, nm in enumerate(names):
            p.rot(nm, x=14.0 * e, z=4.0 * e)
        p.rot("jaw", x=-20.0 * e)
    c.clip("dead", 30, dead, False)
    return c


def build_all():
    return {
        "r135_hiveling": hiveling(),
        "r135_shield_bearer": shield_bearer(),
        "r135_jet_elite": jet_elite(),
        "r135_veil_stalker": veil_stalker(),
        "r135_plate_brute": plate_brute(),
        "r135_beam_sniper": beam_sniper(),
        "r135_strider": strider(),
        "r135_crawler": crawler(),
        "r135_wasp_drone": wasp_drone(),
        "r135_auto_turret": auto_turret(),
        "r135_mountain_titan": mountain_titan(),
        "r135_mech_colossus": mech_colossus(),
        "r135_sea_leviathan": sea_leviathan(),
        "r135_air_gunship": air_gunship(),
    }
