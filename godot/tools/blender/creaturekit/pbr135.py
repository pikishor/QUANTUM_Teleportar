"""Wave 135 (w135-enemies, owner round 9 item 5 "some of them look lego based"): the creature builder with real materials.

CreatureW135 is a creaturekit Creature that also records a SURFACE KIND per piece (`c.kind("steel")` before adding pieces) and exports two UV sets:
  TEXCOORD_0  a box projection of the rest pose (0.5 m per tile): the detail NORMAL MAP of assets/shaders/foe_creature_w135.gdshader (panel seams, rivets and scratches on hard
              surfaces, scales and pores on skin; assets/textures/foe_w135_detail_*.png, made by tools/blender/make_w135_detail.py)
  TEXCOORD_1  x = metallic + 2 * hard (hard = the panel map, else the skin map), y = roughness
Hard-surface shapes: rbox (a rounded box, a superellipsoid: bevelled edges catch the light instead of a lego cube), plate (a thin rounded armour plate), ring, piston.
"""
import math

import bpy
from mathutils import Euler, Vector

import lib
from lib import Creature, R

KINDS = {                     # metallic, roughness, hard
    "steel": (0.85, 0.38, 1),
    "gunmetal": (0.75, 0.5, 1),
    "paint": (0.15, 0.45, 1),       # painted armour / ceramic plates
    "rubber": (0.0, 0.85, 1),
    "chitin": (0.05, 0.3, 0),       # glossy organic shell
    "skin": (0.0, 0.62, 0),
    "glass": (0.3, 0.08, 1),
    "glow": (0.0, 0.3, 1),
}


class CreatureW135(Creature):
    def __init__(self, name):
        super().__init__(name)
        self._kind = "skin"
        self.piece_kind = []

    def kind(self, k):
        self._kind = k
        return self

    def _tag(self):
        while len(self.piece_kind) < len(self.pieces):
            self.piece_kind.append(self._kind)

    # every primitive of the base class appends to self.pieces: tag after each call
    def _add(self, *a, **kw):
        super()._add(*a, **kw)
        self._tag()

    def tube(self, *a, **kw):
        super().tube(*a, **kw)
        self._tag()

    def add_skin(self, nodes, edges, color_fn, bones, subdiv=2, target_tris=1800, glow_fn=None):
        lib.add_skin_piece(self, nodes, edges, color_fn, bones, subdiv, target_tris, glow_fn)
        self._tag()

    # ---- hard-surface shapes ---------------------------------------------------------------------------------------------------------------
    def rbox(self, c, size, color, bones, rot=(0, 0, 0), glow=0.0, e=0.22, segs=12, rings=8, taper=(1.0, 1.0)):
        """A rounded box (superellipsoid, exponent e: 0.1 = sharp with a thin bevel, 0.5 = pillow). taper scales the +z end in x / y like Creature.box."""
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        m = Euler((R(rot[0]), R(rot[1]), R(rot[2])), "XYZ").to_matrix()

        def sp(w, ex):
            return math.copysign(abs(w) ** ex, w)
        verts, faces = [], []
        for k in range(rings + 1):
            th = -math.pi / 2 + math.pi * k / rings
            for j in range(segs):
                ph = -math.pi + 2.0 * math.pi * j / segs
                x = sp(math.cos(th), e) * sp(math.cos(ph), e)
                y = sp(math.cos(th), e) * sp(math.sin(ph), e)
                z = sp(math.sin(th), e)
                t = 0.5 + 0.5 * z
                kx = lib.lerp(1.0, taper[0], t)
                ky = lib.lerp(1.0, taper[1], t)
                p = m @ Vector((x * hx * kx, y * hy * ky, z * hz))
                verts.append((c[0] + p.x, c[1] + p.y, c[2] + p.z))
        for k in range(rings):
            for j in range(segs):
                a, b = k * segs + j, k * segs + (j + 1) % segs
                faces.append((a, b, b + segs, a + segs))
        self._add(verts, faces, color, bones, True, glow)

    def plate(self, c, size, color, bones, rot=(0, 0, 0), glow=0.0, taper=(1.0, 1.0)):
        self.rbox(c, size, color, bones, rot, glow, e=0.16, segs=12, rings=6, taper=taper)

    def ring(self, c, r, w, color, bones, rot=(0, 0, 0), glow=0.0, segs=16):
        """A torus-ish band of radius r and tube radius w (rotor guards, coil rings, lens rims)."""
        m = Euler((R(rot[0]), R(rot[1]), R(rot[2])), "XYZ").to_matrix()
        pts = []
        verts, faces = [], []
        sm = 6
        for j in range(segs):
            a = 2.0 * math.pi * j / segs
            for i in range(sm):
                b = 2.0 * math.pi * i / sm
                p = Vector(((r + w * math.cos(b)) * math.cos(a), (r + w * math.cos(b)) * math.sin(a), w * math.sin(b)))
                p = m @ p
                verts.append((c[0] + p.x, c[1] + p.y, c[2] + p.z))
        for j in range(segs):
            for i in range(sm):
                a0 = j * sm + i
                a1 = j * sm + (i + 1) % sm
                b0 = ((j + 1) % segs) * sm + i
                b1 = ((j + 1) % segs) * sm + (i + 1) % sm
                faces.append((a0, b0, b1, a1))
        del pts
        self._add(verts, faces, color, bones, True, glow)

    def piston(self, a, b, r, col_outer, col_inner, bones, segs=10):
        """A hydraulic piston from a to b: a fat sleeve over the first half, a thin bright rod beyond it."""
        a, b = Vector(a), Vector(b)
        mid = a.lerp(b, 0.55)
        self.kind("gunmetal")
        self.tube([a, mid], [r, r * 0.95], col_outer, bones, segs=segs)
        self.kind("steel")
        self.tube([mid, b], [r * 0.55, r * 0.55], col_inner, bones, segs=segs)

    # ---- build and export ------------------------------------------------------------------------------------------------------------------
    def build(self, ao=True):
        self._tag()
        counts = [len(p["verts"]) for p in self.pieces]
        arm_obj, ob = super().build(ao)
        me = ob.data
        vkind = []
        for n, k in zip(counts, self.piece_kind):
            vkind += [k] * n
        uv0 = me.uv_layers.new(name="UVMap")
        uv1 = me.uv_layers.new(name="UVPbr")
        for poly in me.polygons:
            n = poly.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for li in poly.loop_indices:
                vi = me.loops[li].vertex_index
                p = me.vertices[vi].co
                if ax == 0:
                    u, v = p.y, p.z
                elif ax == 1:
                    u, v = p.x, p.z
                else:
                    u, v = p.x, p.y
                uv0.data[li].uv = (u * 2.0, v * 2.0)
                k = KINDS.get(vkind[vi] if vi < len(vkind) else "skin", KINDS["skin"])
                uv1.data[li].uv = (k[0] + 2.0 * k[2], k[1])
        me.uv_layers.active = uv0
        return arm_obj, ob


def sub_of(c, name):
    """A creature that shares c's skeleton (for an extra mesh node of the same glb: the plate brute's breakable plates)."""
    s = CreatureW135(name)
    for n in c.order:
        b = c.bones[n]
        s.bone(n, tuple(b["head"]), tuple(b["tail"]), b["parent"])
    return s


def build_extra(sub, arm_obj):
    """Builds `sub` (from sub_of) as a separate skinned mesh object named sub.name on the main armature."""
    own_arm, ob = sub.build()
    ob.parent = arm_obj
    ob.modifiers["Armature"].object = arm_obj
    bpy.data.objects.remove(own_arm, do_unlink=True)
    ob.name = sub.name
    return ob


def export(arm_obj, mesh_obj, path, extra=()):
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    for o in extra:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=False, export_yup=True, export_materials="NONE", export_extras=False,
                              export_cameras=False, export_lights=False, export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_morph=False,
                              export_texcoords=True, export_normals=True, export_vertex_color="ACTIVE", export_force_sampling=True, export_optimize_animation_size=False)
