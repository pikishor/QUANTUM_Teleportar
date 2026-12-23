# w147-models-anim progress (Animation 6, Visuals 7, Vehicles 7; score_w146 gap 1)

Worktree `.claude/worktrees/wf_46cede75-6f5-1`, base origin/main 02857b3d.

## Plan
1. Civilians: real human bodies (Quaternius Universal Base Characters, CC0, already in `art_sources/`) in clothes, skinned in the crowd's ONE draw call by a bone-animation texture baked from the
   Quaternius Universal Animation Library (CC0): walk / jog with foot-locked legs, idle, talk, phone, folded arms, sit, sit-talk, cower. The old citizen.glb stays (fallback, `W147_OLD=1`).
2. Hero: foot lock over the captured clips and the gap between walk and jog; numeric foot-slide test.
3. Cars: near car materials and shapes.
4. Frames LOW / HIGH before / after, frame strips, perf gate.

## What was built (`W147_OLD=1` = wave 146 look and motion, for before / after)
- **People**: Quaternius CC0 bodies in clothes, 3 meshes (3034 / 855 / 341 triangles), skinned on the GPU by a bone-animation texture (18 clips). The nearest 4 / 5 / 8 (LOW / MED / HIGH) use the
  detailed mesh. Gait clips play by distance. A walker turns about the foot he stands on, goes where he faces, walks round a prop instead of sliding, and walks round a corner instead of jumping
  to his new line. Terrace people sit, talk, drink and use a phone.
- **Hero**: `HeroFootLock` (last stage of the leg pose) holds a planted foot in the world with two-bone IK and lifts a foot that is left behind. The armour plates reflect the street, dark boots.
  The walk / jog mix for 1.7 to 4.6 m/s (`HeroClips.gap_on`) is built but OFF (`W147_GAP=1`): `test_hero_motion_hold` asks for the IK gait there, and the lock plants that one too.
- **Cars**: lacquer, round wheel arches, lens lamps on the near cars; spokes and door seams on the middle ring. The car MESHES are unchanged.

## Numbers
- Hero slide, cm per metre (limit 2.5): walk 0.03 to 0.10, brisk 1.5 to 1.8, run 0.03 to 0.10, sprint 1.0 to 1.1 with 18 to 21 contact frames. Wave 146: walk 16.6, brisk 20.0, sprint 4.8 (its run
  already passed). Three starts and stops: 2.4 to 3.1 cm each (limit 5), wave 146 203 cm.
- After the restart F5 (starts and stops) failed in about half the runs (8.8, 12.7 cm): on a hard stop the planted foot was out of the leg's reach and got dragged, and a step's lift was lost with the leg at
  full stretch. Now such a foot is picked up in the same frame (`DRAG`, `CLEAR`), and a sprinter's sole comes down on the street (`FAST_Y`). No limit was changed. A first `DRAG` of 8 mm broke the walk's
  cadence in `test_hero_motion_hold`; 35 mm keeps it. Films of the final hero: `low_hero_final.mp4`, `high_hero_final.mp4`, `*_final_strip.jpg`; the other films are from before this fix.
- Flaky, not from this branch: `test_slice_life` (moving cars near the hero; fails the same check with `W147_OLD=1`). `test_combat_feel` (60 s, also with `W147_OLD=1`) and `test_big_city` time out on the
  shared machine and pass with `--timeout=450`. Seen once: `test_superhero_hero` "takedown: the body lunges" (later runs pass), cause not found.
- People slide: walk 2.14, run 0.32 cm per metre (single people up to 7).
- Gate: LOW 96 draws / 155,216 triangles, MED 126 / 276,947, HIGH 144 / 380,529, all OK.
- **How the gate counts the crowd**: Godot's counter adds a MultiMesh whose mesh has an LOD chain ONCE, not once per instance. That was already so for the wave 146 crowd (it showed as 1,074). The new
  meshes first had no LOD chain, were counted in full, and the gate said OVER (LOW 163,597, MED 309,906). They now have the chain every imported model gets, so they are counted as before. What the GPU
  really gets for the crowd went DOWN: LOW 31,968 to 21,152, MED 41,256 to 34,895 (hidden and behind-camera people are no longer submitted). The gate's totals understate every such MultiMesh.

## Not done
- The car meshes and the hero mesh are the old ones (new materials only). MED has 3 k triangles left, so denser meshes need budget freed first.

## Checker (2026-12-23)
- Under flock, to the end: `test_w147_hero_feet` PASS; with `W147_OLD=1` FAIL 4 of 18 (walk 15.7, brisk 19.5, sprint 3.9 cm per m, start/stop 279 cm). This run: walk 0.05, brisk 1.98, run 0.06, sprint 0.79,
  start/stop 2.4. F3 (run) also passes on the old code. `test_w147_people` PASS; with `W147_OLD=1` it stops at its first check (not skinned), so P2 to P6 have no separate old-code number.
- **Fixed: `test_art_library` failed (1 of 77)** on the branch: the `AmbientCrowdHi` node was a 46th MultiMesh family (limit 45). The detailed people are now OFF by default (`W147_HI=1` turns them
  on; meshes and code kept). The nearest people use the 855 triangle near mesh. The close-up people in the films above that show the detailed mesh are therefore NOT what ships. To turn it on,
  fold another MultiMesh family first. The limit was not raised.
- `tests/bot_vehicle_realism.gd`: its empty street also hides the detailed people.
- Passing on this branch: `test_art_library`, `test_ambient`, `test_smoke`, `test_w147_people` (after the change); `test_citizen_models`, `test_npc_life`, `test_humanoid_wiring` (before it).
- P5 note: its "never more than wave 146" line leaves the detailed mesh's extra triangles out; with the detail off there are none.
- Gate after the change (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`, exit 0, airfield views PASS): total draws / triangles LOW 96 / 144,364, MED 125 / 273,729, HIGH 143 / 377,065.
