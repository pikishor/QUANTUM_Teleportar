"""Wave 136 (w136-leftovers): Blender bodies for the classic EnemyManager monsters and the five verb bosses + the overseer, to the wave 135 enemy bar.

Before: the monsters (brute, stalker, walker, pouncer, mender, phasewright) wore a third-party cartoon pack (googly eyes, horns and a halo + pitchfork devil: the toy look of owner
round 9 item 5), and the overseer and the verb bosses (smelter, bulwark, hound, skimmer) were ONE model, the operative trooper, only tinted and scaled. Now each has its own
body built with the wave 135 kit (creaturekit/pbr135.py CreatureW135: rounded armour plates, joints, pistons, glowing details, a surface kind per piece -> metallic / roughness,
detail normal map UVs) and the clips idle walk run attack hit dead. Exported as assets/models/foes/em136_<type>.glb; the game loads them through EmLookW136
(scripts/enemies/em_look_w136.gd). Sizes: built at the trooper's height (about 1.85 m); the game applies the type's `scale` as before, so hit capsules are unchanged.

Every body carries `c.muzzle` (game model space at scale 1: x right, y up, -z forward): where the shots leave the gun / maw in the aim pose.
Blender axes: x = right, y = forward, z = up (game: x, -z, y). Facing +Y.
"""
import math

import lib
import species
import species_w135 as w135
from pbr135 import CreatureW135
from species_w135 import Held, aim, mul, tower_shield


def b2g(p):
    """Blender (x right, y forward, z up) -> game body space (x right, y up, z back)"""
    return (round(p[0], 3), round(p[2], 3), round(-p[1], 3))


def _biped(name, P):
    return w135._biped(name, P)


def scale_creature(c, k):
    """Scales a built-up creature (pieces and bones) by k about the origin (for a kit body authored at another size)."""
    for pc in c.pieces:
        pc["verts"] = [v * k for v in pc["verts"]]
    for n in c.order:
        c.bones[n]["head"] = c.bones[n]["head"] * k
        c.bones[n]["tail"] = c.bones[n]["tail"] * k


def gun(c, G, body_col, glow, length=0.62, bore=0.07, rings=3, kind="gunmetal", stock=True):
    """A forearm gun in the aim pose of Held G: a receiver, a barrel with cooling rings, a glowing bore. Returns the muzzle (Blender, posed)."""
    c.kind(kind)
    G.rbox(G.h(0, 0.0, 0.02), (0.17, 0.32, 0.2), body_col, e=0.3)
    if stock:
        G.plate(G.h(0, -0.14, 0.09), (0.12, 0.16, 0.05), mul(body_col, 1.3))
    G.tube([G.h(0, 0.12, 0.02), G.h(0, length * 0.6, 0.02), G.h(0, length, 0.02)], [bore * 1.2, bore, bore * 0.85], body_col, segs=12)
    for i in range(rings):
        yy = 0.2 + (length - 0.3) * i / max(1, rings - 1)
        c.kind("glow")
        G.ring(G.h(0, yy, 0.02), bore * 1.15, 0.013, glow, rot=(90, 0, 0), glow=0.9, segs=12)
    c.kind("glow")
    G.ellipsoid(G.h(0, length + 0.02, 0.02), (bore * 0.7, 0.03, bore * 0.7), glow, glow=1.0, segs=8, rings=3)
    return G.h(0, length + 0.05, 0.02)


# ------------------------------------------------------------------------------------------------------------------------------------------------
# the EnemyManager monsters
# ------------------------------------------------------------------------------------------------------------------------------------------------

def brute():
    """Warden (EM brute, commander, pulse): a heavy armoured hive warden, slate armour with pale plates, a pulse reactor on the back (the pulse ring), a heavy gauntlet gun."""
    dark, plate, gl = (0.13, 0.15, 0.19), (0.72, 0.74, 0.78), (0.55, 0.85, 1.0)
    c = _biped("em136_brute", {"skin": (0.24, 0.26, 0.3), "skin2": (0.32, 0.34, 0.38), "dark": dark, "plate": plate, "armor": (0.2, 0.22, 0.27), "glow": gl, "hunch": 0.07,
                                "head": (0.1, 0.16, 0.1), "head_lift": -0.03, "eyes": 2, "plates": 4, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True,
                                "fist": 0.11, "arm_r": 0.09, "leg_r": 0.13, "shoulder": 0.32, "stance": 0.2, "chest_w": 1.6, "s": (1.15, 1.05, 1.0), "rs": 1.3, "amp": 0.75, "ribs": 4,
                                "armswing": 0.25, "skin_tris": 1700})
    # chest cuirass: three layered plates, a pale gorget
    c.kind("paint")
    c.plate((0, 0.28, 1.38), (0.62, 0.12, 0.42), plate, ["chest", "spine"], rot=(-8, 0, 0))
    c.plate((0, 0.27, 1.12), (0.5, 0.1, 0.22), mul(plate, 0.85), ["spine"], rot=(4, 0, 0))
    c.plate((0, 0.18, 1.6), (0.42, 0.18, 0.1), mul(plate, 0.9), ["chest", "neck"])
    c.kind("glow")
    c.box((0, 0.35, 1.36), (0.24, 0.02, 0.03), gl, ["chest"], glow=1.0)
    # the pulse reactor on the back: a drum with coil rings and vents
    c.kind("steel")
    c.tube([(0, -0.26, 1.08), (0, -0.3, 1.36), (0, -0.28, 1.66)], [0.17, 0.2, 0.16], dark, ["chest", "spine"], segs=14)
    for z in (1.18, 1.36, 1.54):
        c.kind("glow")
        c.ring((0, -0.3, z), 0.2, 0.022, gl, ["chest", "spine"], glow=0.9, segs=16)
    c.kind("gunmetal")
    for sx in (-1, 1):
        c.piston((sx * 0.16, -0.22, 1.66), (sx * 0.3, -0.12, 1.5), 0.03, dark, (0.6, 0.62, 0.65), ["chest"])
    # helmet crest
    c.kind("paint")
    c.plate((0, 0.32, 1.84), (0.08, 0.3, 0.14), plate, ["head"], rot=(-20, 0, 0))
    G = Held(c, "r")
    m = gun(c, G, dark, gl, length=0.66, bore=0.08)
    aim(c, [("r", 40.0, 24.0)])
    c.muzzle = b2g(m)
    return c


def stalker():
    """Stalker: a lean hunched predator, long blade arms, a bladed tail, a crest; dark teal hide with a lighter back and glowing gill seams."""
    gl = (0.3, 1.0, 0.7)
    c = _biped("em136_stalker", {"skin": (0.12, 0.2, 0.18), "skin2": (0.2, 0.3, 0.26), "dark": (0.05, 0.08, 0.08), "plate": (0.62, 0.66, 0.56), "armor": (0.14, 0.2, 0.2), "glow": gl,
                                  "hunch": 0.16, "head": (0.08, 0.22, 0.08), "eyes": 4, "plates": 3, "spines": 6, "tail": True, "tail_blade": True, "blades": True, "crest": 0.8,
                                  "arm_r": 0.05, "leg_r": 0.085, "shoulder": 0.22, "stance": 0.15, "chest_w": 0.95, "s": (1.0, 1.05, 1.02), "rs": 1.0, "amp": 1.15, "ribs": 5,
                                  "belly_glow": True, "lean": 10.0, "skin_tris": 1700})
    c.kind("chitin")
    for sx in (-1, 1):                               # gill plates down the flanks
        for k in range(3):
            c.plate((sx * 0.17, 0.08, 1.4 - 0.1 * k), (0.03, 0.16, 0.06), (0.1, 0.16, 0.15), ["chest", "spine"], rot=(0, 0, sx * 12))
            c.kind("glow")
            c.box((sx * 0.19, 0.08, 1.37 - 0.1 * k), (0.01, 0.12, 0.012), gl, ["chest", "spine"], glow=0.9)
            c.kind("chitin")
    # a bone spur cannon fused to the right forearm (stalkers spit bolts)
    G = Held(c, "r", 36.0, 20.0)
    c.kind("chitin")
    G.tube([G.h(0, -0.08, 0.04), G.h(0, 0.24, 0.03), G.h(0, 0.46, 0.04)], [0.06, 0.05, 0.035], (0.5, 0.52, 0.44), segs=9)
    c.kind("glow")
    G.ellipsoid(G.h(0, 0.47, 0.04), (0.04, 0.03, 0.04), gl, glow=1.0, segs=8, rings=3)
    aim(c, [("r", 36.0, 20.0)])
    c.muzzle = b2g(G.h(0, 0.5, 0.04))
    return c


def walker():
    """Shell walker: a squat armoured carrier hauling a mortar on its back (the shell lobber), thick legs, a visor slit; rust-red plates over dark hide."""
    gl = (1.0, 0.55, 0.25)
    rust, dark = (0.46, 0.22, 0.16), (0.12, 0.09, 0.08)
    c = _biped("em136_walker", {"skin": (0.22, 0.16, 0.14), "skin2": (0.3, 0.22, 0.18), "dark": dark, "plate": (0.7, 0.62, 0.5), "armor": rust, "glow": gl, "hunch": 0.12,
                                 "head": (0.11, 0.14, 0.09), "head_lift": -0.06, "eyes": 2, "plates": 3, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True,
                                 "fist": 0.1, "arm_r": 0.08, "leg_r": 0.14, "shoulder": 0.3, "stance": 0.22, "chest_w": 1.5, "s": (1.18, 1.1, 0.95), "rs": 1.3, "amp": 0.7, "ribs": 3,
                                 "armswing": 0.4, "skin_tris": 1600})
    # the mortar: a fat tube on a turntable over the back, ammo drums, a brace to the hips
    c.kind("gunmetal")
    c.rbox((0, -0.3, 1.36), (0.48, 0.3, 0.42), (0.2, 0.17, 0.15), ["chest", "spine"], e=0.28)
    c.tube([(0.0, -0.36, 1.5), (0.0, -0.3, 1.86), (0.0, -0.2, 2.12)], [0.15, 0.14, 0.13], (0.16, 0.14, 0.13), ["chest"], segs=16)
    c.kind("steel")
    c.ring((0.0, -0.2, 2.12), 0.14, 0.03, (0.5, 0.48, 0.45), ["chest"], segs=16)
    c.kind("glow")
    c.ellipsoid((0.0, -0.2, 2.13), (0.1, 0.1, 0.02), gl, ["chest"], glow=1.0, segs=12, rings=3)
    for sx in (-1, 1):
        c.kind("paint")
        c.tube([(sx * 0.3, -0.34, 1.16), (sx * 0.3, -0.34, 1.46)], [0.1, 0.1], rust, ["chest", "spine"], segs=12)
        c.kind("glow")
        c.ring((sx * 0.3, -0.34, 1.31), 0.1, 0.012, gl, ["chest", "spine"], glow=0.8, segs=12)
        c.kind("gunmetal")
        c.piston((sx * 0.18, -0.3, 1.0), (sx * 0.2, -0.32, 1.3), 0.03, dark, (0.6, 0.6, 0.6), ["hips", "spine"])
    # a visor slit across the face
    c.kind("glow")
    c.box((0, 0.48, 1.69), (0.18, 0.02, 0.025), gl, ["head"], glow=1.0)
    aim(c, [])
    c.muzzle = b2g((0.0, -0.2, 2.16))
    return c


def pouncer():
    """Pouncer: a small long-legged leaper, low crouch, hooked claws, a spined back and a whip tail; pale sand hide with dark bands."""
    gl = (1.0, 0.85, 0.3)
    c = _biped("em136_pouncer", {"skin": (0.46, 0.38, 0.26), "skin2": (0.56, 0.48, 0.34), "dark": (0.16, 0.12, 0.08), "plate": (0.82, 0.78, 0.66), "armor": (0.3, 0.24, 0.16),
                                  "glow": gl, "hunch": 0.2, "head": (0.085, 0.17, 0.08), "eyes": 4, "plates": 2, "spines": 7, "tail": True, "tail_blade": True, "crest": 0.5,
                                  "arm_r": 0.05, "leg_r": 0.1, "shoulder": 0.2, "stance": 0.17, "chest_w": 0.9, "s": (0.95, 1.0, 0.9), "rs": 1.0, "amp": 1.3, "ribs": 4, "lean": 14.0,
                                  "skin_tris": 1600, "strike": 1.3})
    c.kind("chitin")
    for sx in (-1, 1):                               # hooked fore-claws (the pounce strike)
        for k in range(2):
            c.cone((sx * 0.43, 0.36 + 0.03 * k, 0.86), (sx * 0.47, 0.6 + 0.04 * k, 0.72), 0.022, (0.85, 0.8, 0.7), ["fore_" + ("l" if sx < 0 else "r")], segs=5, tip_glow=0.6)
        c.plate((sx * 0.17, -0.02, 0.62), (0.08, 0.2, 0.16), (0.3, 0.24, 0.16), ["thigh_" + ("l" if sx < 0 else "r")])
    aim(c, [])
    c.muzzle = b2g((0.0, 0.5, 1.5))
    return c


def mender():
    """Mender (heals its pack): a tall slender figure in layered robes of chitin plates, a healing lantern-staff, glowing sacs along the back; pale violet with green-cyan glow."""
    gl = (0.4, 1.0, 0.75)
    c = _biped("em136_mender", {"skin": (0.32, 0.28, 0.38), "skin2": (0.42, 0.38, 0.48), "dark": (0.12, 0.1, 0.16), "plate": (0.8, 0.78, 0.86), "armor": (0.26, 0.22, 0.32),
                                 "glow": gl, "hunch": 0.04, "head": (0.085, 0.16, 0.1), "eyes": 2, "plates": 0, "spines": 0, "tail": False, "crest": 1.2, "arm_r": 0.05,
                                 "leg_r": 0.085, "shoulder": 0.22, "stance": 0.13, "chest_w": 1.0, "s": (1.0, 1.0, 1.08), "rs": 1.0, "amp": 0.8, "ribs": 0, "skin_tris": 1500})
    # the robe: overlapping long plates from the waist down (riding the hips and thighs)
    c.kind("chitin")
    for k in range(8):
        a = -math.pi * 0.85 + (2 * math.pi * 0.85) * k / 7
        x, y = math.sin(a) * 0.2, -math.cos(a) * 0.15 + 0.02
        side = "l" if x < 0 else "r"
        c.plate((x, y, 0.72), (0.14, 0.04, 0.5), (0.3, 0.26, 0.36) if k % 2 else (0.36, 0.32, 0.42), ["hips", "thigh_" + side], rot=(math.degrees(-math.cos(a)) * 0.15, 0, math.degrees(a)), taper=(1.3, 1.0))
    # glowing sacs down the back
    for k in range(4):
        c.kind("glow")
        c.ellipsoid((0, -0.16, 1.52 - 0.12 * k), (0.07, 0.05, 0.06), gl, ["chest", "spine"], glow=0.85, segs=10, rings=5)
    # the lantern-staff in the right hand (aim pose: held forward): a long shaft, a cage and a glowing core (the heal beam comes out of it)
    G = Held(c, "r", 28.0, 18.0)
    c.kind("steel")
    G.tube([G.h(0, 0.0, -0.75), G.h(0, 0.0, 0.0), G.h(0, 0.02, 0.62)], [0.025, 0.025, 0.022], (0.5, 0.48, 0.55), segs=8)
    for k in range(4):
        a = 2 * math.pi * k / 4
        G.tube([G.h(0.0, 0.02, 0.62), G.h(math.cos(a) * 0.09, 0.02 + math.sin(a) * 0.09, 0.76), G.h(0.0, 0.02, 0.9)], [0.012, 0.014, 0.012], (0.6, 0.58, 0.64), segs=6)
    c.kind("glow")
    G.ellipsoid(G.h(0, 0.02, 0.76), (0.065, 0.065, 0.08), gl, glow=1.0, segs=10, rings=5)
    aim(c, [("r", 28.0, 18.0)])
    c.muzzle = b2g(G.h(0, 0.02, 0.76))
    return c


# ------------------------------------------------------------------------------------------------------------------------------------------------
# the bosses: each its own silhouette
# ------------------------------------------------------------------------------------------------------------------------------------------------

def overseer():
    """Overseer: a tall Vael commander, a high crested helm and a floating halo ring, a long cape of plates, a staff-cannon; violet and bone."""
    vi, bone, dark = (0.72, 0.3, 1.0), (0.82, 0.78, 0.7), (0.14, 0.1, 0.2)
    c = _biped("em136_overseer", {"skin": (0.24, 0.18, 0.32), "skin2": (0.32, 0.24, 0.42), "dark": dark, "plate": bone, "armor": (0.3, 0.22, 0.4), "glow": vi, "hunch": 0.0,
                                   "head": (0.09, 0.15, 0.11), "eyes": 2, "plates": 0, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True, "crest": 1.6,
                                   "arm_r": 0.065, "leg_r": 0.1, "shoulder": 0.27, "stance": 0.15, "chest_w": 1.3, "s": (1.0, 1.0, 1.12), "rs": 1.1, "amp": 0.7, "ribs": 4, "skin_tris": 1700})
    # breastplate and the pale crest helm
    c.kind("paint")
    c.plate((0, 0.25, 1.52), (0.5, 0.1, 0.36), bone, ["chest"], rot=(-6, 0, 0))
    c.plate((0, 0.36, 2.02), (0.06, 0.34, 0.3), bone, ["head"], rot=(-28, 0, 0))
    # the halo: a ring floating behind the head, with spikes
    c.kind("glow")
    c.ring((0, -0.2, 2.0), 0.3, 0.025, vi, ["head", "neck"], rot=(80, 0, 0), glow=1.0, segs=24)
    c.kind("steel")
    for k in range(8):
        a = 2 * math.pi * k / 8
        c.cone((math.cos(a) * 0.3, -0.21, 2.0 + math.sin(a) * 0.3), (math.cos(a) * 0.44, -0.24, 2.0 + math.sin(a) * 0.44), 0.025, bone, ["head", "neck"], segs=4, tip_glow=0.6)
    # the cape: a column of hinged plates down the back to the calves
    c.kind("chitin")
    for k in range(7):
        z = 1.56 - 0.2 * k
        w = 0.5 + 0.05 * k
        bn = ["chest"] if k < 2 else (["spine"] if k < 3 else ["hips", "thigh_l", "thigh_r"] if k < 5 else ["thigh_l", "thigh_r", "shin_l", "shin_r"])
        c.plate((0, -0.2 - 0.04 * k, z), (w, 0.04, 0.24), (0.26, 0.16, 0.36) if k % 2 else (0.32, 0.2, 0.44), bn, rot=(-8 - 2 * k, 0, 0))
        c.kind("glow")
        c.box((0, -0.18 - 0.04 * k, z - 0.1), (w * 0.8, 0.012, 0.012), vi, bn, glow=0.6)
        c.kind("chitin")
    # the staff-cannon (right hand)
    G = Held(c, "r", 40.0, 24.0)
    c.kind("steel")
    G.tube([G.h(0, -0.5, 0.02), G.h(0, 0.1, 0.02), G.h(0, 0.75, 0.02)], [0.03, 0.035, 0.03], (0.55, 0.5, 0.45), segs=8)
    c.kind("paint")
    G.rbox(G.h(0, 0.72, 0.02), (0.14, 0.2, 0.14), dark, e=0.3)
    for k in range(3):
        a = 2 * math.pi * k / 3
        c.kind("steel")
        G.cone(G.h(math.cos(a) * 0.05, 0.8, 0.02 + math.sin(a) * 0.05), G.h(math.cos(a) * 0.1, 1.0, 0.02 + math.sin(a) * 0.1), 0.03, bone, segs=4)
    c.kind("glow")
    G.ellipsoid(G.h(0, 0.88, 0.02), (0.06, 0.06, 0.06), vi, glow=1.0, segs=10, rings=5)
    aim(c, [("r", 40.0, 24.0)])
    c.muzzle = b2g(G.h(0, 0.9, 0.02))
    return c


def smelter():
    """Smelter (the hazard verb): a hunched furnace-bodied hulk, a glowing grill in the belly, chimney stacks on the back, a crucible cannon for a right arm; soot and molten magenta."""
    mo, soot, iron = (1.0, 0.3, 0.9), (0.1, 0.09, 0.09), (0.3, 0.27, 0.26)
    c = _biped("em136_smelter", {"skin": (0.2, 0.17, 0.16), "skin2": (0.26, 0.22, 0.2), "dark": soot, "plate": (0.6, 0.55, 0.5), "armor": iron, "glow": mo, "hunch": 0.18,
                                  "head": (0.1, 0.13, 0.09), "head_lift": -0.1, "eyes": 2, "plates": 0, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True,
                                  "fist": 0.13, "arm_r": 0.1, "leg_r": 0.15, "shoulder": 0.36, "stance": 0.22, "chest_w": 1.9, "s": (1.25, 1.1, 0.92), "rs": 1.45, "amp": 0.6, "ribs": 0,
                                  "armswing": 0.3, "lean": 10.0, "skin_tris": 1700})
    # the furnace: a barrel belly of riveted iron with a glowing grill
    c.kind("steel")
    c.rbox((0, 0.14, 1.22), (0.66, 0.56, 0.56), iron, ["spine", "chest"], e=0.45)
    c.kind("glow")
    for k in range(4):
        c.box((0, 0.43, 1.06 + 0.1 * k), (0.4, 0.02, 0.035), mo, ["spine", "chest"], glow=1.0)
    c.kind("gunmetal")
    for k in range(3):
        c.ring((0, 0.14, 1.0 + 0.2 * k), 0.34, 0.025, (0.4, 0.36, 0.34), ["spine", "chest"], rot=(0, 0, 0), segs=18)
    # chimney stacks on the back, glowing at the lips
    for sx, h in ((-0.18, 0.55), (0.0, 0.7), (0.18, 0.5)):
        c.kind("steel")
        c.tube([(sx, -0.24, 1.4), (sx, -0.3, 1.4 + h)], [0.07, 0.06], soot, ["chest"], segs=10)
        c.kind("glow")
        c.ring((sx, -0.3, 1.4 + h), 0.06, 0.014, mo, ["chest"], glow=1.0, segs=10)
    # the crucible cannon: a heavy pot on the right forearm, a spout, a glowing pour
    G = Held(c, "r", 30.0, 22.0)
    c.kind("steel")
    G.rbox(G.h(0, 0.1, 0.04), (0.34, 0.42, 0.34), iron, e=0.4)
    G.ring(G.h(0, 0.3, 0.04), 0.17, 0.03, (0.5, 0.46, 0.44), rot=(90, 0, 0), segs=16)
    G.tube([G.h(0, 0.3, 0.04), G.h(0, 0.5, 0.06)], [0.11, 0.08], soot, segs=12)
    c.kind("glow")
    G.ellipsoid(G.h(0, 0.52, 0.06), (0.075, 0.03, 0.075), mo, glow=1.0, segs=10, rings=3)
    aim(c, [("r", 30.0, 22.0)])
    c.muzzle = b2g(G.h(0, 0.55, 0.06))
    return c


def bulwark():
    """Bulwark (the shield verb): a broad juggernaut behind a huge curved tower shield (left arm), a visored helm, a shoulder cannon; ice-white plates, cyan glow."""
    cy, plate, dark = (0.3, 0.94, 1.0), (0.8, 0.84, 0.86), (0.14, 0.17, 0.2)
    c = _biped("em136_bulwark", {"skin": (0.2, 0.24, 0.28), "skin2": (0.26, 0.3, 0.34), "dark": dark, "plate": plate, "armor": (0.6, 0.64, 0.68), "glow": cy, "hunch": 0.06,
                                  "head": (0.11, 0.14, 0.11), "head_lift": -0.05, "eyes": 2, "plates": 4, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True,
                                  "fist": 0.12, "arm_r": 0.1, "leg_r": 0.15, "shoulder": 0.35, "stance": 0.24, "chest_w": 1.8, "s": (1.2, 1.1, 1.0), "rs": 1.4, "amp": 0.6, "ribs": 3,
                                  "armswing": 0.2, "skin_tris": 1700})
    # helm: a rounded dome with a visor slit and cheek guards
    c.kind("paint")
    c.rbox((0, 0.36, 1.72), (0.3, 0.32, 0.3), plate, ["head"], e=0.4)
    c.kind("glow")
    c.box((0, 0.53, 1.74), (0.2, 0.02, 0.03), cy, ["head"], glow=1.0)
    # the shoulder cannon (right shoulder)
    c.kind("gunmetal")
    c.rbox((0.42, -0.02, 1.78), (0.2, 0.3, 0.18), dark, ["chest"], e=0.3)
    c.tube([(0.42, 0.1, 1.79), (0.42, 0.5, 1.8)], [0.06, 0.05], dark, ["chest"], segs=10)
    c.kind("glow")
    c.ellipsoid((0.42, 0.51, 1.8), (0.04, 0.02, 0.04), cy, ["chest"], glow=1.0, segs=8, rings=3)
    # the tower shield on the left arm, held in front
    L = Held(c, "l", 38.0, 34.0)
    sc = (L.hand.x + 0.18, max(0.9, L.hand.y + 0.22), 1.12)
    tower_shield(c, L, sc, (0.4, 0.44, 0.48), (0.66, 0.7, 0.74), cy, h=1.62, w=1.3, curve=30.0)
    c.kind("steel")
    L.tube([L.h(0, 0, 0), (L.hand.x + 0.12, sc[1] - 0.08, L.hand.z)], [0.035, 0.035], (0.3, 0.33, 0.36), segs=6)
    aim(c, [("l", 38.0, 34.0)])
    c.muzzle = b2g((0.42, 0.54, 1.8))
    return c


def hound():
    """Hound (the hunter verb): a huge armoured war-beast on four legs, a spined back, plated shoulders, a glowing maw that spits; ember orange."""
    old = species.Creature
    species.Creature = CreatureW135
    try:
        c = species.jackal("em136_hound", {"skin": (0.24, 0.16, 0.12), "dark": (0.09, 0.06, 0.05), "plate": (0.8, 0.7, 0.55), "glow": (1.0, 0.55, 0.2)})
    finally:
        species.Creature = old
    c.kind("chitin")
    K = 1.7
    # armour over the shoulders, the back and the skull (added in jackal units before the scale)
    for sx in (-1, 1):
        sd = "l" if sx < 0 else "r"
        c.kind("paint")
        c.plate((sx * 0.13, 0.32, 0.66), (0.1, 0.2, 0.16), (0.36, 0.22, 0.14), ["chest", "fup_" + sd], rot=(0, sx * 18, 0))
        c.plate((sx * 0.12, -0.26, 0.64), (0.1, 0.18, 0.14), (0.32, 0.2, 0.12), ["hips", "bup_" + sd], rot=(0, sx * 16, 0))
    for k in range(4):
        c.kind("paint")
        c.plate((0, -0.2 + 0.15 * k, 0.72), (0.2, 0.13, 0.04), (0.4, 0.26, 0.16), ["spine", "chest", "hips"])
        c.kind("glow")
        c.box((0, -0.2 + 0.15 * k, 0.745), (0.12, 0.01, 0.008), (1.0, 0.55, 0.2), ["spine", "chest", "hips"], glow=0.8)
    c.kind("paint")
    c.plate((0, 0.72, 0.8), (0.1, 0.16, 0.03), (0.42, 0.28, 0.18), ["head"], rot=(-6, 0, 0))
    c.kind("glow")
    c.ellipsoid((0, 0.9, 0.67), (0.03, 0.02, 0.02), (1.0, 0.6, 0.25), ["jaw", "head"], glow=1.0, segs=8, rings=3)
    scale_creature(c, K)
    c.muzzle = b2g((0, 0.95 * K, 0.67 * K))
    return c


def skimmer():
    """Skimmer (the hover verb): a pilot crouched on a hover sled, a curved prow, side fins, thruster pods glowing underneath, a twin gun on the prow; yellow and black."""
    ye, blk = (1.0, 0.85, 0.2), (0.1, 0.1, 0.11)
    c = _biped("em136_skimmer", {"skin": (0.22, 0.2, 0.16), "skin2": (0.3, 0.27, 0.2), "dark": blk, "plate": (0.82, 0.72, 0.3), "armor": (0.6, 0.5, 0.18), "glow": ye, "hunch": 0.1,
                                  "head": (0.09, 0.15, 0.09), "eyes": 2, "plates": 2, "spines": 0, "tail": False, "angular": True, "pauldrons": True, "knees": True, "arm_r": 0.06,
                                  "leg_r": 0.1, "shoulder": 0.25, "stance": 0.2, "chest_w": 1.2, "s": (1.0, 1.0, 0.96), "rs": 1.1, "amp": 0.15, "ribs": 3, "lean": 2.0, "skin_tris": 1500})
    # the sled: on the root bone (it does not walk), under the feet (the deck at 0.06 m, the body hovers on its glow)
    c.kind("paint")
    c.rbox((0, 0.15, 0.0), (1.1, 1.9, 0.14), (0.75, 0.62, 0.2), ["root"], e=0.2, segs=14, rings=6)
    c.rbox((0, 1.0, 0.1), (0.8, 0.5, 0.2), (0.8, 0.68, 0.22), ["root"], rot=(-18, 0, 0), e=0.25, segs=12, rings=6, taper=(0.6, 0.6))
    c.kind("rubber")
    c.rbox((0, 0.1, 0.075), (0.8, 1.2, 0.02), blk, ["root"], e=0.15)
    for sx in (-1, 1):
        c.kind("paint")
        c.plate((sx * 0.62, -0.3, 0.16), (0.08, 0.7, 0.32), blk, ["root"], rot=(0, sx * 20, 0), taper=(1.0, 0.5))
        c.kind("gunmetal")
        c.tube([(sx * 0.42, -0.75, -0.02), (sx * 0.42, -0.75, -0.16)], [0.16, 0.13], blk, ["root"], segs=14)
        c.kind("glow")
        c.ellipsoid((sx * 0.42, -0.75, -0.17), (0.11, 0.11, 0.02), ye, ["root"], glow=1.0, segs=12, rings=3)
        c.tube([(sx * 0.42, 0.75, -0.02), (sx * 0.42, 0.75, -0.12)], [0.12, 0.1], blk, ["root"], segs=12)
        c.ellipsoid((sx * 0.42, 0.75, -0.13), (0.08, 0.08, 0.02), ye, ["root"], glow=1.0, segs=10, rings=3)
    # the twin gun on the prow
    c.kind("gunmetal")
    for sx in (-0.12, 0.12):
        c.tube([(sx, 1.0, 0.26), (sx, 1.5, 0.27)], [0.045, 0.04], blk, ["root"], segs=10)
        c.kind("glow")
        c.ring((sx, 1.5, 0.27), 0.04, 0.01, ye, ["root"], rot=(90, 0, 0), glow=1.0, segs=10)
        c.kind("gunmetal")
    # a control yoke the hands hold
    c.kind("steel")
    c.tube([(0, 0.7, 0.2), (0, 0.6, 0.9)], [0.03, 0.03], (0.4, 0.4, 0.42), ["root"], segs=8)
    c.tube([(-0.25, 0.6, 0.9), (0.25, 0.6, 0.9)], [0.025, 0.025], (0.4, 0.4, 0.42), ["root"], segs=8)
    aim(c, [("l", 30.0, 20.0), ("r", 30.0, 20.0)])
    c.muzzle = b2g((0.0, 1.55, 0.27))
    return c


def phasewright():
    """Phasewright (the teleport verb): a tall slender figure in a split glass mantle, shards floating round the chest, long blade fingers; deep blue and white light."""
    bl, glass = (0.5, 0.7, 1.0), (0.2, 0.3, 0.45)
    c = _biped("em136_phasewright", {"skin": (0.12, 0.14, 0.22), "skin2": (0.18, 0.2, 0.3), "dark": (0.05, 0.06, 0.1), "plate": (0.8, 0.86, 0.95), "armor": (0.2, 0.24, 0.36),
                                      "glow": bl, "hunch": 0.02, "head": (0.075, 0.18, 0.09), "eyes": 2, "plates": 0, "spines": 0, "tail": False, "crest": 1.0, "blades": True,
                                      "arm_r": 0.045, "leg_r": 0.08, "shoulder": 0.22, "stance": 0.13, "chest_w": 1.0, "s": (0.95, 1.0, 1.15), "rs": 0.95, "amp": 0.8, "ribs": 5,
                                      "belly_glow": True, "skin_tris": 1500})
    # the glass mantle: tall split plates rising off the shoulders
    for sx in (-1, 1):
        sd = "l" if sx < 0 else "r"
        c.kind("glass")
        c.plate((sx * 0.3, -0.05, 1.86), (0.06, 0.26, 0.62), glass, ["chest", "arm_" + sd], rot=(0, sx * -14, 0), glow=0.25, taper=(0.4, 0.6))
        c.kind("glow")
        c.box((sx * 0.31, 0.06, 1.86), (0.012, 0.012, 0.5), bl, ["chest"], glow=1.0)
    # shards orbiting the chest (riding the chest bone, apart from the body)
    for k in range(6):
        a = 2 * math.pi * k / 6
        x, y, z = math.cos(a) * 0.74, math.sin(a) * 0.5, 1.35 + 0.22 * math.sin(a * 2.0)
        c.kind("glass")
        c.cone((x, y, z - 0.1), (x * 1.08, y * 1.08, z + 0.16), 0.05, glass, ["chest"], segs=4, glow=0.3, tip_glow=1.0, color_tip=bl)
    c.kind("glow")
    c.ellipsoid((0, 0.24, 1.42), (0.07, 0.03, 0.07), bl, ["chest"], glow=1.0, segs=10, rings=4)
    aim(c, [])
    c.muzzle = b2g((0.0, 0.3, 1.42))
    return c


def build_all():
    return {
        "em136_brute": brute(),
        "em136_stalker": stalker(),
        "em136_walker": walker(),
        "em136_pouncer": pouncer(),
        "em136_mender": mender(),
        "em136_overseer": overseer(),
        "em136_smelter": smelter(),
        "em136_bulwark": bulwark(),
        "em136_hound": hound(),
        "em136_skimmer": skimmer(),
        "em136_phasewright": phasewright(),
        "r136_shield_bearer": w135.shield_bearer(),       # the roster shield bearer with the real tower shield (its own "Shield" node)
        "r136_mountain_titan": w135.mountain_titan(),     # the titan's second pass (faceted strata, not blobs)
    }
