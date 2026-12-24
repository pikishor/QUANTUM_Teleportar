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

## Frames (`w148-look/`, 844x390, left or top = wave 147, right or bottom = wave 148)
`low_*`, `med_*`, `high_*`: hero front and back, two crashed cars (LOW and MED), traffic. `med_*_strip`: 8 frames each of stop, turn, landing, hit, corner, brake.
The strips look over the hero's shoulder, so a start or a stop reads less there than a landing or a hit. `med_people` differs only in small things (hands): the gain
of the detailed people is small in that frame.

## Tests
- `test_w148_vehicle_feel` 17 of 17; with `W148_OLD=1` 12 of 16 fail. `test_w148_hero_weight` 13 of 13; with `W148_OLD=1` 7 of 13 fail.
- `test_anim_w128` passes; under `ANIM_LOAD=60` the pedals hold (0.000 m; old sampling 0.425 m), but its check "the hand is back on the weapon after the cast" fails under that artificial load with either sampling.
- `test_hero_locomotion2` caught a 6 cm pelvis jump of the first weight layer (limit 5 cm): `CharacterRig.weight_step` limits it now, 3 runs of 3 pass.
- `test_vehicle_roster` prints one SCRIPT ERROR from its own line 94 (it sets `process_mode` on a RefCounted); the line is from an earlier wave, the test passes.

## Perf gate (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`)
| tier | total draws | total triangles | verdict |
|---|---|---|---|
| LOW | 97 of 100 (second run 94) | 150,452 of 160,000 (143,168) | OK |
| MED | 125 of 140 | 275,979 of 280,000 (275,955) | OK |
| HIGH | 143 of 160 | 380,435 of 430,000 (380,423) | OK |

The air part passed on all tiers in the first run; the second run (after the last car change, 4 triangles a car) was cut off by a time limit before the air part.

## Where the budget came from
- The merged near mesh holds the wheels and the sedan shell once for sedan, taxi and patrol car.
- The body under the armour keeps 30 % (trunk, legs) or 50 % (arms) of its triangles; the hair, which the first fit had eaten, got them (653 triangles, wave 147 had 317).
- Plaza sets ride in the street kit window with a simple far version.

## Not done (more)
- Near traffic is still flat in colour and simple at 4 m on LOW and MED (about 1,300 triangles a car): MED has 4,000 triangles left.
- A crash film on HIGH shows only the side of one car (the hero stood in it).

## Checker (w148-look)
- Reviewed the diff against 3cd62578, the frames and both new tests. No file deleted.
- Fixed: the crash damage read as white horizontal streaks (scrape stripes 4 to 10 cm apart), like a broken picture. It is now torn flakes on creased facets (`car_common.gdshaderinc`, `car_paint.gdshader`); `med_crash.jpg` / `low_crash.jpg` refilmed. Test: `test_w148_vehicle_feel` #4 (source check, the headless runner draws nothing).
- `test_w148_vehicle_feel`: 18 of 18; `W148_OLD=1`: 12 of 17 fail. `test_w148_hero_weight`: 13 of 13; `W148_OLD=1`: 7 of 13 fail.
- Still weak: near traffic is flat in colour at about 4 m on LOW and MED; hero starts and stops and the detailed people are small gains in the frames; the folds look speckled at 390 lines.
- Not rerun by the checker: the perf gate (this change is fragment shading only) and the other existing tests. The air part of the gate should be rerun at the merge.
