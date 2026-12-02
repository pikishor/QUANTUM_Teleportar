"""Wave 136 (w136-leftovers): the EnemyManager monsters and bosses (brute, stalker, walker, pouncer, mender, overseer, smelter, bulwark, hound, skimmer, phasewright) and the
roster shield bearer / mountain titan rebuilt with the wave 135 enemy kit (creaturekit/species_w136.py): assets/models/foes/em136_<type>.glb and r136_<id>.glb, one skinned mesh
(plus the shield bearer's skinned "Shield" node), clips idle walk run attack hit dead, UV0 = detail normal projection, UV1 = metallic / roughness (creaturekit/pbr135.py).
The game loads em136 bodies through EmLookW136 (scripts/enemies/em_look_w136.gd) and r136 through RosterLookW135.gltf_for. Prints each body's muzzle (EmLookW136.MUZZLE).
Run:  .venv-tools/bin/python tools/blender/model_foes_w136.py [id ...]"""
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
import species_w136  # noqa: E402

want = [a for a in sys.argv[1:] if not a.startswith("-")]
outdir = os.path.join(helpers.MODELS_DIR, "foes")
os.makedirs(outdir, exist_ok=True)
t0 = time.time()
made = species_w136.build_all()
for name, c in made.items():
    if want and name not in want:
        continue
    new_scene()
    arm_obj, mesh_obj = c.build()
    tris = sum(len(p.vertices) - 2 for p in mesh_obj.data.polygons)
    extra = [pbr135.build_extra(sub, arm_obj) for sub in getattr(c, "extra", [])]
    path = os.path.join(outdir, name + ".glb")
    pbr135.export(arm_obj, mesh_obj, path, extra)
    print("FOE136 %-20s muzzle=%s tris=%d bones=%d clips=%s (%.1fs) %d bytes" % (name, getattr(c, "muzzle", None), tris, len(c.order), ",".join(c.clips.keys()), time.time() - t0, os.path.getsize(path)))
