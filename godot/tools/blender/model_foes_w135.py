"""Wave 135 (w135-enemies): the roster-2 bodies rebuilt in Blender (creaturekit/species_w135.py), assets/models/foes/r135_<id>.glb: one skinned mesh, clips idle walk run attack hit dead
(jump), vertex paint + glow mask, UV0 = detail normal map projection, UV1 = metallic / roughness (creaturekit/pbr135.py). The game loads them through RosterLookW135 (scripts/roster/roster_look_w135.gd).
Run:  .venv-tools/bin/python tools/blender/model_foes_w135.py [r135_id ...]"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "creaturekit"))
import bpy  # noqa: E402,F401
import helpers  # noqa: E402
from helpers import new_scene  # noqa: E402
import pbr135  # noqa: E402
import species_w135  # noqa: E402

want = [a for a in sys.argv[1:] if not a.startswith("-")]
outdir = os.path.join(helpers.MODELS_DIR, "foes")
os.makedirs(outdir, exist_ok=True)
t0 = time.time()
made = species_w135.build_all()
for name, c in made.items():
    if want and name not in want:
        continue
    new_scene()
    arm_obj, mesh_obj = c.build()
    tris = sum(len(p.vertices) - 2 for p in mesh_obj.data.polygons)
    extra = [pbr135.build_extra(sub, arm_obj) for sub in getattr(c, "extra", [])]
    path = os.path.join(outdir, name + ".glb")
    pbr135.export(arm_obj, mesh_obj, path, extra)
    print("FOE135 %-20s tris=%d bones=%d clips=%s (%.1fs) %d bytes" % (name, tris, len(c.order), ",".join(c.clips.keys()), time.time() - t0, os.path.getsize(path)))
