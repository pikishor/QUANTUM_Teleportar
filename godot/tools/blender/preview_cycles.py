#!/usr/bin/env python3
"""w148: look-dev pictures of GLB models without a GPU, a display or the game (Cycles on the CPU).

  .venv-tools/bin/python tools/blender/preview_cycles.py OUT.png MODEL.glb[:Object] [...] [--views front3q,side] [--w 700 --h 360] [--dist 7] [--z 0.7] [--paint 0.5,0.03,0.03]

Each model is one row, each view one column. Car paint is a coated metal, vertex colours drive the other surfaces. Not the game's shaders: use tools/carv2_lineup.sh for those.
"""
import math
import os
import sys

import bpy
from mathutils import Vector
from PIL import Image


def mat(name, base=None, metal=0.0, rough=0.5, coat=0.0, vcol=False, flat=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = 0.04
    if base is not None:
        b.inputs["Base Color"].default_value = (*base, 1)
    if vcol:
        a = m.node_tree.nodes.new("ShaderNodeVertexColor")
        m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m


def main(argv):
    out = argv[0]
    models, views, w, h, dist, cz, paint = [], ["front3q", "side", "rear3q"], 700, 360, 7.0, 0.65, (0.45, 0.02, 0.02)
    i = 1
    while i < len(argv):
        a = argv[i]
        if a.startswith("--"):
            v = argv[i + 1]
            i += 1
            if a == "--views":
                views = v.split(",")
            elif a == "--w":
                w = int(v)
            elif a == "--h":
                h = int(v)
            elif a == "--dist":
                dist = float(v)
            elif a == "--z":
                cz = float(v)
            elif a == "--paint":
                paint = tuple(float(x) for x in v.split(","))
        else:
            models.append(a)
        i += 1
    tiles = []
    for spec in models:
        path, _, only = spec.partition(":")
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=path)
        sc = bpy.context.scene
        mp = mat("p", paint, 0.35, 0.3, 1.0)
        mg = mat("g", (0.01, 0.012, 0.015), 0.0, 0.03, 1.0)
        md = mat("d", None, 0.1, 0.35, 0.3, vcol=True)
        mn = mat("n", paint, 0.35, 0.3, 1.0)
        for o in list(bpy.data.objects):
            if o.type != "MESH":
                continue
            show = (o.name == only) if only else not ("LOD" in o.name or o.name.startswith("Door"))
            o.hide_render = not show
            tag = o.data.uv_layers[0].data if o.data.uv_layers else None
            near = any(s.material and s.material.name.startswith(("Near", "Lod")) for s in o.material_slots)
            for s in o.material_slots:
                n = s.material.name if s.material else ""
                s.material = mp if n.startswith("Paint") else mg if n.startswith("Glass") else mn if near else md
            if near and tag is not None:                       # the one-surface cars: the tag in uv0.x picks the colour
                mats = [mp, mg, mat("tyre", (0.012, 0.012, 0.013), 0, 0.8), mat("trim", (0.02, 0.02, 0.022), 0, 0.5), mat("chrome", (0.6, 0.62, 0.65), 1, 0.2),
                        mat("head", (0.9, 0.9, 0.95), 0, 0.1), mat("tail", (0.6, 0.01, 0.01), 0, 0.2)]
                o.data.materials.clear()
                for m in mats:
                    o.data.materials.append(m)
                for f in o.data.polygons:
                    t = tag[f.loop_indices[0]].uv[0]
                    f.material_index = 0 if t < 0.12 else 1 if t < 0.35 else 2 if t < 0.49 else 3 if t < 0.6 else 4 if t < 0.69 else 5 if t < 0.88 else 6
        bpy.ops.mesh.primitive_plane_add(size=80)
        bpy.context.object.data.materials.append(mat("floor", (0.12, 0.12, 0.13), 0, 0.45))
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = 3.0
        sun.data.angle = 0.03
        sun.rotation_euler = (math.radians(48), 0, math.radians(200))
        sc.collection.objects.link(sun)
        wd = bpy.data.worlds.new("w")
        sc.world = wd
        wd.use_nodes = True
        nt = wd.node_tree
        g = nt.nodes.new("ShaderNodeTexGradient")
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp2 = nt.nodes.new("ShaderNodeMapping")
        mp2.inputs["Rotation"].default_value = (0, math.radians(90), 0)
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.0
        cr.color_ramp.elements[0].color = (0.75, 0.85, 1.0, 1)
        cr.color_ramp.elements[1].position = 1.0
        cr.color_ramp.elements[1].color = (0.05, 0.05, 0.06, 1)
        e = cr.color_ramp.elements.new(0.49)
        e.color = (0.9, 0.9, 0.95, 1)
        e = cr.color_ramp.elements.new(0.52)
        e.color = (0.12, 0.12, 0.13, 1)
        sp = nt.nodes.new("ShaderNodeSeparateXYZ")
        mth = nt.nodes.new("ShaderNodeMath")
        mth.operation = "MULTIPLY_ADD"
        mth.inputs[1].default_value = -0.5
        mth.inputs[2].default_value = 0.5
        nt.links.new(tc.outputs["Generated"], sp.inputs[0])
        nt.links.new(sp.outputs["Z"], mth.inputs[0])
        nt.links.new(mth.outputs[0], cr.inputs[0])
        nt.links.new(cr.outputs[0], nt.nodes["Background"].inputs[0])
        sc.render.engine = "CYCLES"
        sc.cycles.samples = 20
        sc.cycles.use_denoising = False
        sc.cycles.max_bounces = 3
        sc.render.resolution_x, sc.render.resolution_y = w, h
        sc.view_settings.view_transform = "Standard"
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        cam.data.lens = 50
        sc.collection.objects.link(cam)
        sc.camera = cam
        row = []
        d = dist
        for v in views:
            pos = {"front3q": (-d * 0.62, d * 0.7, 1.6), "rear3q": (d * 0.62, -d * 0.7, 1.9), "side": (d * 1.05, 0, 1.0), "front": (0, d, 1.1), "rear": (0, -d, 1.4),
                   "top": (0, -0.01, d * 1.3), "high": (-d * 0.5, -d * 0.7, 3.0), "head": (-d * 0.4, d * 0.6, cz)}[v]
            cam.location = pos
            cam.rotation_euler = (Vector((0, 0, cz)) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
            p = out + ".tmp.png"
            sc.render.filepath = p
            bpy.ops.render.render(write_still=True)
            row.append(Image.open(p).convert("RGB"))
            os.remove(p)
        tiles.append(row)
    s = Image.new("RGB", (w * len(views), h * len(tiles)))
    for r, row in enumerate(tiles):
        for c, im in enumerate(row):
            s.paste(im, (c * w, r * h))
    s.save(out, quality=90)


main(sys.argv[1:])
