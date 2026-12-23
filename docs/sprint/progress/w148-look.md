# w148-look progress (Visuals, Animation, Vehicles)

Branch `w148-look` from 3cd62578. `W148_OLD=1` in the environment brings back every wave 147 look and feel (old models in `assets/models/w147/`, old suit textures in `assets/textures/w147/`).

## Done
- **Cars** (own work, `tools/blender/carv2/`, no third-party geometry): new bodies for all 20 kinds with pillars, window seals, shut lines, arches, bumpers, grilles, lamps with projectors, mirrors, plates; near-traffic meshes rebuilt.
- **Hero suit** (own work, `tools/blender/model_hero_suit.py`, on the CC0 Quaternius body): panel seams, recesses, bolts, vents, straps, spine lames, holster, new combat boots at human size; 2K atlas. Preview: `tools/blender/preview_hero.py`.
- **Hero weight** (`scripts/characters/hero_weight.gd`): starts, stops, turns, landings and hits move the pelvis over feet that stay planted.
- **Vehicle feel**: wheels stay on the road while the body rolls, dives and squats; axles knock one after the other; tyres leave rubber (`skid_marks.gd`, one draw while there are marks); locked tyres smoke.
- **Vehicle damage**: folds in the sheet metal, scrapes down to primer and steel, bent wheels; repair straightens everything.
- **People**: the detailed people (W147_HI) are on in every tier. The family they need came from folding the plaza sets into the street kit's merged mesh, so the city still has 45.
- **Pilot feet (test_anim_w128)**: SceneTree emits `process_frame` before the nodes' `_process`, so the test compared the machine of this frame with the pilot of the last one. Under load 3 or 4 physics ticks lie between the two. No drawn frame shows it. The test now samples after every node; the limit (5 cm) is the same. `ANIM_SAMPLE_OLD=1 ANIM_LOAD=60` shows the old fault.

## Not done
- **W147_GAP** stays off: `test_hero_motion_hold` asks for the IK gait between the clips, and that test may not be weakened.

## How to see it
`tools/w148_film.sh TAG QUALITY OUTDIR` (844x390); before = the same with `W148_OLD=1`.
