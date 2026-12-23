"""Look-dev of the hero suit on the base body without a display and without the game (Cycles on the CPU): OUT.jpg GLB TEXDIR [set] [--views front,back,side,boot]. Colours follow the shader's
palette roughly (plate, accent, dark, fabric, glow); the shape and the atlas are the point."""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
out, glb, tex = sys.argv[1:4]
sets = sys.argv[4] if len(sys.argv) > 4 and not sys.argv[4].startswith("--") else "vanguard"
views = sys.argv[sys.argv.index("--views") + 1].split(",") if "--views" in sys.argv else ["front", "back", "side"]
PAL = {6: (0.42, 0.47, 0.55), 7: (0.02, 0.35, 0.42), 8: (0.16, 0.17, 0.19), 9: (0.09, 0.1, 0.12), 11: (0.35, 0.3, 0.2), 12: (0.8, 0.6, 0.2), 13: (0.05, 0.25, 0.3)}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets_incoming/characters/hero/Superhero_Male_FullBody.gltf"))
for o in list(bpy.data.objects):
    if o.parent is None:
        o.rotation_mode = "XYZ"
        o.rotation_euler = (0, 0, math.pi)
    for s in getattr(o, "material_slots", []):
        m = bpy.data.materials.new("suit")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (0.05, 0.055, 0.065, 1)
        b.inputs["Roughness"].default_value = 0.55
        s.material = m
have = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=glb)


def img(n, cs):
    i = bpy.data.images.load(os.path.join(tex, n))
    i.colorspace_settings.name = cs
    return i


alb, nor, orm = img("hero_suit_albedo.jpg", "sRGB"), img("hero_suit_normal.png", "Non-Color"), img("hero_suit_orm.jpg", "Non-Color")
mats = {}
for o in set(bpy.data.objects) - have:
    if o.type != "MESH":
        continue
    if sets not in str(o.get("sets", "")).split(","):
        o.hide_render = True
        continue
    k = int(o.get("kind", 6))
    if k not in mats:
        m = bpy.data.materials.new("k%d" % k)
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        if k == 10:
            b.inputs["Emission Color"].default_value = (0.2, 0.9, 1, 1)
            b.inputs["Emission Strength"].default_value = 4
        else:
            ta, tn, to = (nt.nodes.new("ShaderNodeTexImage") for _ in range(3))
            ta.image, tn.image, to.image = alb, nor, orm
            mul = nt.nodes.new("ShaderNodeMixRGB")
            mul.blend_type = "MULTIPLY"
            mul.inputs[0].default_value = 1
            mul.inputs[2].default_value = (*[min(1, c * 2.2) for c in PAL[k]], 1)
            nm = nt.nodes.new("ShaderNodeNormalMap")
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            for a, c in ((ta.outputs[0], mul.inputs[1]), (mul.outputs[0], b.inputs["Base Color"]), (tn.outputs[0], nm.inputs["Color"]), (nm.outputs[0], b.inputs["Normal"]),
                         (to.outputs[0], sep.inputs[0]), (sep.outputs[1], b.inputs["Roughness"]), (sep.outputs[2], b.inputs["Metallic"])):
                nt.links.new(a, c)
        mats[k] = m
    for s in o.material_slots:
        s.material = mats[k]
    if not o.material_slots:
        o.data.materials.append(mats[k])
sc = bpy.context.scene
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.42, 0.55, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
for loc, e, s in (((2.5, 3, 3.5), 260, 1.2), ((-3, -2.5, 3), 220, 1.0), ((-2, 3, 1), 60, 2)):
    d = bpy.data.lights.new("l", "AREA")
    d.energy, d.size = e, s
    ob = bpy.data.objects.new("l", d)
    ob.location = loc
    ob.rotation_euler = (Vector((0, 0, 1)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(ob)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.lens = 60
sc.render.engine = "CYCLES"
sc.cycles.samples = 24
sc.cycles.use_denoising = False
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = 560, 760
V = {"front": ((0.9, 3.4, 1.35), (0, 0, 0.98)), "back": ((-0.9, -3.4, 1.5), (0, 0, 0.98)), "side": ((3.5, 0.3, 1.1), (0, 0, 0.98)), "chest": ((0.35, 1.5, 1.45), (0, 0, 1.28)),
     "boot": ((0.95, 0.75, 0.55), (0.1, 0.02, 0.25)), "leg": ((0.8, 1.5, 0.75), (0.08, 0, 0.55)), "bust": ((-0.45, -1.5, 1.6), (0, 0, 1.3))}
from PIL import Image  # noqa: E402
ims = []
for v in views:
    e, t = V[v]
    cam.location = e
    cam.rotation_euler = (Vector(t) - Vector(e)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = out + "_%s.png" % v
    bpy.ops.render.render(write_still=True)
    ims.append(Image.open(sc.render.filepath).convert("RGB"))
    os.remove(sc.render.filepath)
s = Image.new("RGB", (sum(i.width for i in ims), ims[0].height))
x = 0
for i in ims:
    s.paste(i, (x, 0))
    x += i.width
s.save(out, quality=90)
