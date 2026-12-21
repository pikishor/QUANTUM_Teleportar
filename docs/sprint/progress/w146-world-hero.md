# w146-world-hero progress (WORLD AND HERO LOOK, score_w145 gap 1: Visuals 6, World 6, Animation 6)

Fresh worktree from origin/main b781000f (no earlier partial w146 work was found in other worktrees or branches).
Nothing of the city, the map or the game was shrunk or removed. Every change adds to the code that was there, behind a `W146*_OLD=1` switch for before / after:
`W146L_OLD` (no lantern rows), `W146T_OLD` (no terraces, no terrace sitters), `W146G_OLD` (the hero's weights snap as in w145), `W146D_OLD` (every door marker drawn).

## What is in
| Item | Where | Proof |
|---|---|---|
| **LANTERN ROW, a second set-piece type**: night-market streets with strings of paper lanterns (warm steady glow, the district neon among them) and festival bunting hung facade to facade 5 to 7.5 m over the road, a lettered NIGHT MARKET banner over both ends of each row. 14 rows, 450 lanterns in the core; the market street next to the spawn and the avenue x = 0 of the walk frames always carry one | `scripts/world/city_lantern_row.gd` (new), hooked in `city.gd` / `street_detail.gd` | `tests/test_w146_lantern_row.gd` L1..L4 PASS; `W146L_OLD=1 W146T_OLD=1` FAIL 9 of 14 |
| Lantern cost: NO node, NO draw call (rides in the street-detail window mesh), two LOD levels (full within 56 m, a body of 3-segment cables and every second lantern to 190 m, nothing beyond); strings are checked to end inside facades and to stay in the open street (no string through a podium) | same | L2, L3 (6.6k triangles at the spawn on MED: 3 rows full, 4 bodies; 0 far away) |
| **Denser sidewalk life: cafe terraces** (round table, two chairs facing each other, an eight-panel parasol in the district fabric) on the wide core sidewalks, 14 m from the road centre: never on the walkers' band, in a door lane, on a bench / bus stop, in a building or a kit prop; every face along a lantern row that has room carries some. 356 sets, 712 chairs. The table is solid (near-window physics shape, no node) | `street_detail.gd` (new kind TERRACE, `_terraces`, `_terrace`) | T1, T2 PASS; old FAIL |
| **People at the terraces**: pooled crowd slots sit down on the chairs near the hero (LOW 4, MED 6, HIGH 8 at once), stay 18..50 s, run from gunfire like everybody, never sit down in the camera's view; nothing new is built or drawn | `scripts/ambient/terrace_life.gd` (new), hooked in `ambient_city.gd` | seen seated in `after_*_street_noon` (two at the first terrace, more down the row) |
| **Smoother gait / body language**: the hero's aim stance (knees 6 cm down, hips back) came in and went out in ONE frame at every FIRE press / release, and the run lean (0.2 rad) vanished in one frame at every take-off and came back in one at the landing. The aim weight now eases in over 0.2 s (out 0.26 s), the run weight follows the speed at 3.2 / s, both through a smoothstep | `scripts/characters/hero_anim_tree.gd` (`step`) | `tests/test_w146_gait_glide.gd` (real touch: FIRE, stick, JUMP) PASS 7/7; `W146G_OLD=1` FAIL 3 (crouch step 6.0 cm per frame against 0.8 cm now; run weight 1.00 per frame against 0.10; chest lean 0.200 rad per frame against 0.019). `test_w144_hero_anim` still PASS |
| **Paid for by a door-marker window**: the door glow MultiMesh drew all 2130 doors of the city in every frame (8.5k triangles) though a glow beyond the fog is under a pixel. It now draws only the doors within 300 m of the camera (162 at the spawn), re-filled every 24 m; every door within 150 m stays drawn, hinted / open doors keep their glow | `scripts/interiors_gameplay/door_markers.gd` | `tests/test_w146_door_window.gd` (stick walk of 79 m) PASS 6/6; `W146D_OLD=1` FAIL D1 (2130 of 2130 drawn); `test_interior_gameplay` still holds "ONE MultiMesh holds every door" |
| Perf probe: `BOT_TRIS=1` lists the triangles of every visible family (how the door markers were found) | `tests/bot_perf.gd` (`_tri_census`, additive) | `PERF tris by family` line |

## Perf gate (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`, staged view, 1280x720): exit 0
| Tier | w145 (score / builder notes) | w146 old switches (measured here) | w146 | Budget | Verdict |
|---|---|---|---|---|---|
| LOW total draws / triangles | 98 / 150.2k | - | **98 / 149.6k** | 100 / 160k | OK (no new draw call) |
| MED total draws / triangles | 125 / 274.5k | 125 / 274.5k | **125 / 274.0k** | 280k | OK (lanterns + terraces 11k, paid by the door window) |
| HIGH total draws / triangles | 143 / 377.7k | - | **143 / 378.3k** | 430k | OK |
| Air views (tools/air_perf.sh) LOW / MED / HIGH | PASS | - | PASS / PASS / PASS | | OK |
Without the door window the same build measured MED 285.7k (OVER): the window is what keeps the new content inside the gate.

## Frames (844x390, HUD off, fixed 30 fps game time): `docs/sprint/progress/w146-world-hero/`
Tool: `godot/tools/w146_world_hero.sh TAG QUALITY OUTDIR` (bot `godot/tests/bot_w146_world_hero.gd`). `before_*` = all four `W146*_OLD=1` switches (the wave 145 city and hero), `after_*` = this branch, LOW (0) and HIGH (2).
Views: street_noon, street_dusk, avenue_noon (the plain walk frames: avenue x = 0), market_noon / market_dusk (the market street by the spawn), terrace_noon, run_a, aim_fire.
`cmp_<tier>_<view>.jpg` = before (top) / after (bottom).
What the frames show: terrace_noon (`cmp_high_terrace_noon.jpg`, the same spot before / after), a parasol table with two people seated at it where the sidewalk was bare; street_noon, lantern strings and bunting over the avenue, parasols down the sidewalk with people seated at the tables (before: an empty sidewalk); market_dusk, the market street under coloured lanterns and pennants; avenue_noon, the row is far (a NIGHT MARKET board and small lanterns at 60+ m: a small change from that spot).

## Fixed / not fixed (score_w145 gap 1)
| Gap | Status |
|---|---|
| A second district or set-piece type | FIXED: LANTERN ROW (14 night-market rows, 450 lanterns, banners), tests + frames |
| Denser sidewalk life | FIXED: 356 cafe terraces with seated people near the hero (pooled crowd slots), tests + frames |
| Smoother gait | FIXED (body-language weights): aim stance and run lean glide instead of snapping, real-touch test. The captured leg cycle itself was not changed (test_hero_motion_hold, test_hero_locomotion2 untouched) |
| Pay with LODs / impostors / pooling inside the perf gate | FIXED: door-marker window (-12k MED triangles), lantern LOD levels, terraces in the street-detail near window, sitters from the crowd pool; gate exit 0 on all tiers |
| Model pass on hero, cars, civilians (CC0 swaps) | NOT FIXED: no new hero / car / civilian model this wave. The props added are own-made geometry in the street kit's style; no CC0 pack was downloaded (kenney.nl answers 403 here, the local art_sources hold only licence files for the furniture kit) |
| HIGH frames | DONE for this pass (before / after at HIGH, 844x390) |

## Existing tests rerun on this branch (every Godot run under `flock /tmp/w137_godot.lock`)
| Test | Result |
|---|---|
| test_w145_skyway, test_art_library (WINDOW_MED 13500 untouched: 13283), test_city_variety, test_interior_gameplay (ONE MultiMesh holds every door), test_street_w1242c, test_life_w123, test_hero_motion_hold, test_hero_locomotion2, test_w144_hero_anim, test_perf_budget, test_world, test_street_w124 (every street kind incl. Terrace >= 10, no prop in a door lane, the stick through 8 dressed doors) | PASS |
| test_slice_life | first run FAIL 1 of 92 ("a near car is driving by": no near car above 4 m/s within 50 m at that tick); all `W146*_OLD=1` PASS; rerun on this branch PASS 92/92. A traffic-timing check, not touched by this change (no RNG stream of the traffic is used by the new code) |
| New: test_w146_lantern_row (15), test_w146_gait_glide (7), test_w146_door_window (6) | PASS; old switches FAIL 9 / 3 / 1 |
Not run: the whole suite (tools/test_all.sh) and CI; the shared machine was held by a 55-minute run of another worktree for about two hours of this session.

## Checker (wave 146)
Reviewed the diff against origin/main b781000f and ran every new test to the end under `flock /tmp/w137_godot.lock`, on the new code and with each old switch.

| Test | New code | Old switch |
|---|---|---|
| test_w146_lantern_row | PASS (15 checks) | `W146L_OLD=1 W146T_OLD=1` FAIL 9 of 14; `W146L_OLD=1` alone FAIL 7 of 14; `W146T_OLD=1` alone FAIL 3 of 15 |
| test_w146_gait_glide | PASS 7/7 | `W146G_OLD=1` FAIL 3 of 7 (crouch 6.0 cm in one frame, run weight 1.00 per frame, chest lean 0.200 rad) |
| test_w146_door_window | PASS 8/8 (6 of the builder + D4, D5) | `W146D_OLD=1` FAIL 1 of 8 (2130 of 2130 drawn) |

### Fixed by the checker (commit 84234620)
The door-glow shader is `fog_disabled`, so the builder's reason "a glow beyond the fog is under a pixel" did not hold: a door frame at 300 m is still about 3 px tall on the phone, and the window cut it in one step.
| Problem | Fix | Test (fails on the builder's window) |
|---|---|---|
| A rumour-hinted door beyond 300 m lost its glow (in wave 145 it glowed at any distance; it is the player's target) | `door_markers.gd`: a hinted door (alpha >= 0.9) stays in the drawn part at any distance | D4: FAIL "a hinted door 1523 m away is drawn while hinted (false)" |
| Markers popped in / out at the window's edge | `door_glow.gdshader`: new uniform `far_fade` (0 = off: the towns' doors and `W146D_OLD=1` are unchanged); the city markers fade from 216 m to 270 m of view distance, inside the 276 m the window always holds. A hinted door never fades | D5: FAIL "the glow fades out by 0 m" |

### Rerun after the fix
| Run | Result |
|---|---|
| test_interior_gameplay, test_render_glitches, test_open_world_freedom (the other users of the door markers / the glow shader) | PASS |
| `PERF_CHECK=1 tools/perf_report.sh 0 1 2` staged view | LOW 96 total draws / 149.2k; MED 125 / 274.0k of 280k; HIGH 143 / 378.3k: all OK |
| Air views of the gate (LOW, MED, HIGH) | PASS, PASS, PASS; the gate exits 0 |

### Corrections to the builder's report
- LOW total draws are 96 to 98 from run to run (this run 96; the builder's 98). The task quotes 95; wave 145 already measured 98, so this branch does not raise it, and it adds no draw call.
- The frames show what the report says (terrace_noon, market_dusk and street_noon comparison sheets were looked at).
- Still NOT done: the CC0 model pass on hero, cars and civilians; the leg cycle itself; the whole suite and CI on this branch.
