# w144-hero-city: hero and city (Visuals 5, Animation 4, World 5)

Source: `docs/sprint/score_w143.md` gap 1: "the hero is one stiff pose ... a posed, animated hero (run, aim, recoil, hit-react, vault) and a city that reads lit and lived in, seen in plain walk frames, not just in blasts".
Nothing removed: every change adds to the code that was there. Old behaviour: `W144_OLD=1` (no hero tree), `W143W_OLD=1` (no mood).

## What was built

### Hero: an AnimationTree of body-language clips (`godot/scripts/characters/hero_anim_tree.gd`)
- The hero already had captured legs (HeroClips, Quaternius UAL, CC0, `assets/anim/hero_clips.res`) and a procedural rig (CharacterRig with the arms in two-hand IK on the weapon). The rig's own recoil and flinch were small (about 2 cm of head motion per shot), so in a frame he read as one pose.
- New: `HeroAnimTree`, a child node of PlayerBody holding an AnimationPlayer (library "hero": rest, run, aim, recoil, hit_l, hit_r, vault, authored keyframe clips) and an AnimationTree:
  `loco` BlendSpace1D (rest..run by ground speed) -> `aim` Blend2 -> Add2 + OneShot `recoil` -> Add2 + OneShot `hit` (Blend2 of hit_l / hit_r by the side the hit came from) -> Add2 + OneShot `vault` -> output.
- The clips animate channels of the node (chest pitch / twist / roll, pelvis y / z, recoil, flinch, arm pump, crouch). PlayerBody advances the tree by its own pausable frame time (manual callback mode) and adds the channels to the rig inputs after Locomotion / HeroAnimPolish / HeroCast, before `CharacterRig.apply()`. The rig is never posed from here, so the hands stay on the grips and the planted feet stay planted (test_hero_motion_hold still passes 115 of 115).
- Triggers: every shot (`PlayerBody.fire_flash`) fires `recoil`; every hit (`PlayerBody.flinch`, from `Player.damage`) fires `hit` to the side away from the attacker; a vault (`Traversal.count`, `last_kind == VAULT`) fires `vault`; the run blend follows the ground speed; the aim stance follows aiming or firing (on the street FIRE is the aim, auto-aim).
- Cost: 3 nodes, no draws, no triangles, no textures.

### City air (`godot/scripts/world/world_mood_w143.gd`, adopted)
- The w143 visuals-world worktree had written WorldMoodW143 (sun scatter in the haze, twilight street mist, day aerial depth; Environment values only) and its test but never committed them. Reused as-is, wired into `DayNight.apply` after the fog colour. Cost: nothing (no draws, triangles or texture memory).

## Proof

### Test: `godot/tests/test_w144_hero_anim.gd` (real main scene at 844x390, real fingers)
RESULT PASS (19 of 19). `W144_OLD=1`: RESULT FAIL (the hero has no tree).
| Check | New | Old (W144_OLD=1) |
|---|---|---|
| #1 AnimationTree with run, aim, recoil, hit_l, hit_r, vault; BlendSpace1D, Blend2, three OneShots | PASS | FAIL (no tree) |
| #2 FIRE by finger: recoil clip on every shot (8 clips), each kick moves the head 15.4 cm, 7.6 cm backward | PASS | FAIL (rig only: about 2 cm) |
| #3 30 hp hit from the right: hit clip, head knocked 30 cm, 23 cm to the hero's left (away from the hit) | PASS | FAIL |
| #4 stick to the top: run clip carries 1.00 of the blend at 9.9 m/s, chest leans 0.20 rad more, arms pump (gait_arm 1.0) | PASS | FAIL |
| #5 FIRE held: aim clip blends in fully, the stance braces on soft knees | PASS | FAIL |
| #6 0.9 m wall, stick forward + JUMP by finger: the hero vaults, the vault clip plays, the chest dives 0.64 rad | PASS | FAIL |

`godot/tests/test_world_mood_w143.gd`: RESULT PASS (adopted test; `W143W_OLD=1` fails it).

### Existing suites rerun (all PASS)
test_hero_motion_hold (115 checks; it caught a first version whose run clip lowered the pelvis and whose aim clip twisted the chest: feet slid 7 cm and the rocket's left hand left the grip, both fixed by taking those channels out), test_hero_animation_polish, test_hero_locomotion2, test_hero_polish, test_traversal, test_day_night, test_w143_visuals.

### Perf gate (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`)
| Tier | Before (total draws / total tris) | After | Verdict |
|---|---|---|---|
| LOW | 96 / 142.9k | 98 / 148.2k (HUD draws 13 -> 15, run to run) | OK |
| MED | 125 / 279.1k | 125 / 278.2k | OK |
| HIGH | - | 143 / 388.4k | OK |
Air views (`tools/air_perf.sh`, run by the gate): LOW, MED, HIGH all RESULT PASS. Gate exit status 0.

### Frames (844x390, LOW, HUD off, fixed 30 fps game time): `docs/sprint/progress/w144-hero-city/`
`tools/w144_hero_city.sh TAG 0 OUTDIR` (bot `godot/tests/bot_w144_hero_city.gd`): run_a / run_b (sprint down the sidewalk), aim_fire (FIRE held), hit (one frame after a hit from his right), vault (mid-vault), street_noon / street_dusk / avenue_noon (the city alone).
`before_low_*` = origin/main 529d7734, `after_low_*` = this branch. `cmp_hero.jpg` and `cmp_city.jpg` are before (left) / after (right) sheets.
What the frames show: aim_fire, the rifle and shoulders kicked up and back by the shot (before: the arms level); hit, the chest twisted and bent away from the hit (before: upright);
vault, the chest diving forward and turned over the obstacle (before: upright); run, a slightly deeper forward lean (small from the chase camera). City frames: the mood change is mild
(mean pixel difference about 3 of 255); the streets still read as the W143 city.

## Fixed / not fixed
| Gap (score_w143) | Status |
|---|---|
| Hero run, aim, recoil, hit-react, vault, blended in an AnimationTree | FIXED (test #1..#6, frames) |
| City air / fog mood | FIXED, small (adopted WorldMoodW143; sun glow and depth in the haze, visible only as a mild change) |
| CC0 PBR textures on the city at LOW | NOT FIXED this wave: LOW already samples the scanned Poly Haven albedo of roads, sidewalks, brick and concrete (`srf_lo`); a normal tap or more sets cost texture taps the LOW tier is defined without. ambientCG downloads are refused by the network policy (art_sources/polyhaven_pbr/SOURCE.md). |
| Building variety, street props, density | NOT FIXED: LOW total draws are 96-98 of 100 and MED triangles 278k of 280k; the crowd cap is fixed by tests (LOW <= 48). Freeing budget (LOD / impostor of far towers) is the next step and was not done here. |
| Lighting "lit and lived-in" at noon | NOT FIXED beyond the mood: LOW has no shadow maps by design; the w143 height-map march already shades streets at a low sun. |

## Checker (wave 144)
Reviewed the diff against origin/main 529d7734 and reran the new tests to the end under the lock.
- `test_w144_hero_anim`: RESULT PASS. `W144_OLD=1`: RESULT FAIL (no tree; #2..#6 skipped). On origin/main itself the test cannot load (no HeroAnimTree class).
- `test_world_mood_w143`: RESULT PASS. `W143W_OLD=1`: RESULT FAIL (7 of 10: noon scatter 0.000, aerial 0.20).
- Found and fixed: the hit react played at full size for every hit. `Player.damage` passes strength hp / 25 clamped to 0.3..1.5, but `HeroAnimTree.fire(&"hit")` ignored it, so a 5 hp graze threw the head 30 cm, the same as a 30 hp hit. Now the hit's Add2 amount follows the strength (0.3..1.0). New check in #3: a 5 hp graze moves the head 9.9 cm against 29.9 cm for 30 hp. `W144_HITSCALE_OLD=1` (the builder's behaviour) fails it: 30.1 cm against 30.5 cm.
- Not changed, to be read with the frames:
  - The frame bot stages its views with `Input.action_press`, a direct `PlayerBody.flinch(1.3)` and a forced `Traversal._begin`; only the test uses real touch events.
  - The vault frame has no obstacle in it: the hero dives over empty sidewalk.
  - In `cmp_hero.jpg` the run, hit and vault differences are small from the chase camera; only aim_fire reads clearly different.
  - The city rows are as the builder says: fog mood only, about 3 of 255.
- The perf gate was not rerun by the checker; the fix adds no nodes, draws or triangles (one parameter set per hit).
- Reran after the fix: `test_w144_hero_anim` RESULT PASS (20 checks), `test_hero_motion_hold` RESULT PASS.
