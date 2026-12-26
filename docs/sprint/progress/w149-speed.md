# w149-speed: phone speed, budget, stability, store

Branch `w149-speed` from local main 7c939821 (the merged Wave 148 code). Nothing pushed.
The machine was shared with the integrator and two other builders through one lock, so every number here is from a busy machine; where a number is a time, the
process's own CPU time is given beside the wall time.

## 1. Slow-phone simulation: where the frame went
Method of the simulation (unchanged, `tools/w147_throttled_cpu.sh`): the x86 game headless on ONE core (taskset) with a cgroup CPU quota of 1/N. It is not a phone.
What it measures starts 80 frames after loading, with 12 enemies on LOW+.

Found with two probes, not guessed:
- `godot -d --profiling` on `tests/cpu_probe.gd` (the engine's script function profiler; it prints a frame a second). All script on the main thread: about 7 ms a frame.
  Beside it, in the same frames: **`TerrainMesher.build`, 18.5 ms of script a frame on worker threads** (the far ring of the land, about 100 tiles of 1 km, 122 000
  samples of the height function, built again at every start). On one core that worker is in the frame time; on a phone it holds two of the cores for the first
  half minute or more.
- `tests/dev_w149_cpu_knock.gd` (new): the same fight with one part of the game switched off at a time, main-thread CPU time per frame. The full frame is 9 to 10 ms
  of main thread on this machine once the far ring is built, 20 ms of all threads while it is being built. Biggest parts (noise about 1 ms): the world (ambient
  life about 2 ms), the HUD and touch layers about 2 ms, the enemies about 1.5 ms.

### The simulation after the far-ring bake (this branch), two pairs, `tools/w147_throttled_cpu.sh <out> 1 4` (`w149-speed/throttled_pairs.txt`)
| pair | x1 avg / p95 | x4 avg / p95 (measured slowdown of a busy loop) |
|---|---|---|
| Wave 148 (w148-world/throttled_pairs.txt) | 14.4 to 14.8 / 30 to 33 ms | 81 to 88 / 168 to 172 ms (x4.25 to x4.47) |
| now, a | 7.1 / 11.5 ms | 61.5 / 96 ms (x3.46) |
| now, b | 9.2 / 16.8 ms | 52.9 / 76 ms (x4.83) |

So the simulated slow core went from 81 to 88 ms a frame to 53 to 62 ms, and its slow frames from about 170 ms to 76 to 96 ms. It is STILL NOT SMOOTH: 53 ms is
19 frames a second. It is a simulation (one x86 core with a quarter of its time), never a phone. What is left is spread thin: the knock-out probe found no part
above about 2 ms of main thread on this machine (ambient life, HUD and touch layers, enemies), and the engine's own share (physics, scene tree) is the larger half
of the frame under the quota. No further cut was made.

## 2. Budget freed for the other parts (measured, same view, same gate)
Cause found by reading `scripts/world/city_stream.gd`: the window of each of the city's 36 prop families was the whole DISC around the camera. A MultiMesh has one
bounding box, so the engine cannot cull its instances: about two of every three props the frame submitted stood beside or behind the lens.
Fix: the window also leaves out the cells outside the lens's flat wedge (the four corner rays of the frustum laid flat, 28 degrees wider on each side, plus the
reach of the family's mesh and the camera's travel). It is rebuilt a few families a frame while the camera turns, and AT ONCE, before the frame is drawn
(`RenderingServer.frame_pre_draw`), if the view would leave the wedge. Looking steeply down, an orthogonal camera, and `City.update_streaming` (tests, cut cameras)
keep the whole disc. The buildings, the far towers and the lamps keep the whole disc. No prop family casts a shadow, so nothing behind the lens was lit into the
picture. Nothing was removed, no radius, mesh or count changed. `W149V_OLD=1` is the old code.

`PERF_CHECK=1 PERF_AIR=0 tools/perf_report.sh <tier>`, old (`W149V_OLD=1`) and new, one after the other on the merged code (after local main was merged in):

| tier | total draws old -> new (limit) | total triangles old -> new (limit) | triangles FREED | headroom before -> after |
|---|---|---|---|---|
| LOW | 95 -> 95 (100) | 158,524 -> 137,984 (160,000) | 20,540 | 1,476 -> 22,016 |
| MED | 125 -> 123 (140) | 278,659 -> 238,063 (280,000) | 40,596 | 1,341 -> 41,937 |
| HIGH | 143 -> 142 (160) | 381,273 -> 333,683 (430,000) | 47,590 | 48,727 -> 96,317 |

The whole gate on the new code: the staged view OK on LOW, MED and HIGH (table above, exit 0), and `tools/air_perf.sh 0 1 2` (the airfield views the gate adds)
PASS on all three: worst LOW view 95 draws (tank9) and 138,934 triangles (flight); MED 121 draws (heli), 166,758 triangles; HIGH 125 draws, 211,213 triangles.

Spent by this branch: nothing (no new geometry, no new draw). LOW total DRAWS were NOT freed (95 before and after): a family is one draw however few of its
instances are submitted. Freeing draws needs families merged into one mesh, which was not done.

Matching frames, `tools/w149_view_frames.sh` (844x390, the staged view, left old, right new): `docs/sprint/progress/w149-speed/{low,med,high}_{0,1,2}_old_new.jpg`,
numbers in `frames.txt`. Pixels that differ by more than 24/255: LOW 0.36 to 0.59 %, MED 0.07 to 0.51 %, HIGH 0.90 to 1.11 %. Two runs of the SAME new code on
MED differ by 0.12 to 0.31 % (traffic, rain and enemies move by their own clocks), so the MED difference is noise; LOW and HIGH have no second run to compare
with, and I looked at low_0 and high_2 myself: the props, signs and roofs are the same, the differences are cars, rain and enemies.

Cost on the CPU, said plainly: while the camera turns, windows are rebuilt (3.9 of 36 a frame in the test's fast swing, 128 microseconds each headless on this
machine, about 0.5 ms a frame while swinging, nothing while the lens is still). Not measured on a phone.

Test: `tests/test_w149_view_window.gd` (14 checks, headless, about 25 s of CPU): V1 fails on the old code (100 % against the 66 % limit; measured 62 %); V2 to V8
check that nothing the lens can see is ever missing (288 looks, a spin of 47 degrees a frame, a cut to the opposite heading, a 240 m walk with a swinging lens)
and that the reach allowed for each mesh covers its real box.

## 3. Memory and node growth, 4. random failures
- The node count of a trip into the wilds (test_w147_memory_tour T2: +136 nodes in one run, +276 in the next, limit 250): the wildlife pool kept a body for every
  animal ever met. It now keeps 12 and frees the one that has waited longest (`wildlife_world.gd`, `tests/test_w149_wildlife_cap.gd` 5 of 5, C1 and C2 fail
  with `W149P_OLD=1`).
- test_melee_gadgets decoy check: the frag and the mine of the test's own set-up left a 5-star wanted level, hunters arrived and woke the foe (2 of 6 runs
  failed). The set-up clears the heat; 5 of 5 pass (commit 97388f2f). The check itself is unchanged.
- NOT done: the first-hour F8 memory step was not run again on this branch (a 60-minute run does not fit the shared lock), and the other names in HANDOFF's
  list of random failures were not looked at.

## 5. Store
- Trailer of real play with the game's own sound: `godot/tools/release/trailer_w149.sh` + `godot/tests/dev_w149_trailer.gd`. Each scene is its own run of the
  real game under the engine's Movie Maker, which records the picture and the game's own audio mix together; the phone HUD is on and every input is a finger.
  What is staged is written in `docs/store/trailer/trailer_w149.txt`. Nobody has listened to it: the sound was checked by loudness numbers only.
  Result: `docs/store/trailer/trailer_w149_1280x720.mp4`, 23.3 s, four scenes (run 3.5 s, fight 7.2 s, drive 7.7 s, blast 5.0 s), -17.8 LUFS, 11 MB.
  Takes thrown away and why: the first run (the hero ran into a cafe chair: the lane is now probed), the first drive (the car kind was wrong, a car with no
  model: the tool now refuses a scene with a failed check or a script error), two fly takes (ENTER took a taxi, then some other vehicle: NOT fixed, the
  helicopter scene is left out). Weak points I can see in the frames: the touch HUD covers much of the picture, a pickup truck fills the lens for a moment in
  the blast scene, and the chapter card shows at the start of more than one scene (each scene is a new game).
- Tablet and Apple screenshot sets: NOT shot again. One launch at 2560x1440 on the software renderer held the shared lock for 16 minutes (the limit is about
  10), with five more launches to come; I stopped it. The sets in `docs/store/screenshots` are still the Wave 147 ones; the phone set is the Wave 148 one.
- Privacy policy: `docs/PRIVACY_POLICY.md` still has `[PUBLISHER NAME]`, `[CONTACT EMAIL]` and `[DATE OF FIRST RELEASE]` as the only brackets. Left for the owner.

## Regression runs of the systems touched (each alone, own empty user://, under the lock)
test_w149_view_window, test_world (147 checks), test_big_city (49), test_art_library (77), test_w145_skyway, test_city_variety (213), test_w146_lantern_row,
test_fps_w124, test_popin_turns_w135, test_popin_w133, test_identity_w133, test_critic_w133, test_w147_memory_tour (one run), test_w149_wildlife_cap: all PASS at the first run. They ran BEFORE local main's CI rounds 3 and 4 were
merged in (district rows and tests only).

## FIXED / NOT FIXED
| item | state | proof |
|---|---|---|
| (2) triangles freed for the other parts | FIXED: LOW 20,540, MED 40,596, HIGH 47,590 freed, nothing spent | old against new gate runs, frames, test_w149_view_window |
| (2) LOW total draws freed | NOT FIXED: 95 before and after (MED 125 -> 123, HIGH 143 -> 142) | gate runs |
| (1) slow-phone simulation | PARTLY: 81 to 88 ms -> 53 to 62 ms a frame at a quarter core, slow frames 170 -> 76 to 96 ms; still not smooth; a simulation, not a phone | throttled_pairs.txt |
| (1) far ring of the land computed at every start | FIXED (18.5 ms -> 0.8 ms a tile on the workers) | test_w149_far_bake |
| (3) node growth of a trip into the wilds | FIXED (pool of 12 bodies) | test_w149_wildlife_cap; test_w147_memory_tour passed once |
| (3) first-hour F8 memory step | NOT CHECKED (no 60-minute run on this branch) | |
| (4) test_melee_gadgets decoy check | FIXED at the set-up, the check unchanged (5 of 5) | commit 97388f2f |
| (4) the other random failures of HANDOFF | NOT LOOKED AT | |
| (5) trailer of real play with the game's own sound | DONE with limits: 23 s, four scenes, no flight, nobody has listened | docs/store/trailer/trailer_w149* |
| (5) fresh tablet and Apple sets | NOT DONE (a launch took over 16 minutes of the shared lock; stopped) | |
| (5) fresh phone set | NOT DONE on this branch (the Wave 148 set from main is in place) | |
| (5) privacy policy blanks | LEFT as marked blanks for the owner | docs/PRIVACY_POLICY.md |

Not done that a merger should know: `tests/test_w149_view_window.gd` has no `.uid` file yet (the editor import writes it); the perf numbers were measured before
local main's CI rounds 3 and 4 were merged in (district rows built over several frames, tests; after that merge test_w149_view_window, test_w148_rows_spread
and test_w148_district_rows pass, the gate was not run again); my `tools/air_perf.sh 2` run held the shared lock for over
20 minutes (the HIGH air views are two long launches).

## Log
- Store trailer of real play with the game's own sound: `godot/tests/dev_w149_trailer.gd` + `godot/tools/release/trailer_w149.sh` written (Movie Maker records picture and mix in one run).

## Checker section (head checked: 001f84cf, diff against 7c939821)
Read: the source diff, the three new tests, the old / new frames low_0, low_2, high_0, high_2, a frame-a-second sheet of the trailer.

**Fixed by the checker (312e87cc).** The pre-draw hook looked only at the lens's direction. A camera that JUMPED without turning after the city's own update (a
teleport, a warp, a cut) kept the old place's wedge for that frame, and a wedge has next to nothing behind it: 63 instances in view were missing in the new test
V9 (90 m backwards) on the builder's code, 0 now. `late_view` also builds a window again when the camera is more than `step + 14` m from its centre.

**Runs (headless, own empty user://, under the lock).**
| test | new code | old code |
|---|---|---|
| test_w149_view_window (15 checks) | PASS | `W149V_OLD=1` FAIL (V1 100 % against 66 %, V9 13 missing: the old disc had the same one-frame gap) |
| test_w149_wildlife_cap | PASS | `W149P_OLD=1` FAIL (C1, C2, C4) |
| test_w149_far_bake | PASS | `W149F_OLD=1` FAIL (F2 twice, F3) |
| test_stability_w137 | PASS, no script error this run (the `carve` error that HANDOFF lists did not show: not reproduced, not fixed) | |

**Perf gate on the final code** (`PERF_CHECK=1 PERF_AIR=0`, staged view): LOW 95 draws / 138,054 triangles, MED 123 / 238,251, HIGH 142 / 335,353: all OK and in
line with the builder's table (the small differences are traffic and enemies). The airfield views were NOT run again after the builder's run.

**Frames.** Props, signs, roofs and the street are the same old against new. In the LOW pairs the "nearest core" distance differs (159 m against 190 m); the two
halves are separate launches. No frame was filmed with a turning camera: completeness while turning rests on the test (V2, V3, V6).

**What a player sees.** Nothing new on screen from this branch in the first ten minutes: it frees budget and saves some frame time. The trailer is honest real
play but weak as a store trailer: the touch HUD covers much of the picture, chapter cards and radio lines repeat at the start of scenes, a pickup fills the lens
in the last scene, no flight, nobody has heard it. `git diff --no-renames --diff-filter=D --name-only 7c939821` is empty; no test limit or check was loosened.

**Still open (as the builder said).** LOW total draws 95 of 100 (none freed); the slow-core simulation 53 to 62 ms a frame (not smooth; not a phone); tablet and
Apple sets still the Wave 147 frames; the 60-minute memory run not done; the other random failures of HANDOFF not looked at; privacy blanks for the owner.
For the merger: if another branch changes a file of `WorldBake.SOURCES`, run `tools/bake_world.sh` again (test_w149_far_bake F1 says so).
