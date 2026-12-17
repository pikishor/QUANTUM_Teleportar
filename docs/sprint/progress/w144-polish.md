GOAL: wave 144 polish (score_w143 Stability 6, Store 5). Find and fix the cause of the engine error "Parameter material is null" (44 per probe run), the 126 orphan nodes after the vehicle phase, and the heap-corruption abort at quit after CONTINUE / NEW GAME. Add a goals map / objective list players open by touch and smooth the first-hour flow. Nothing removed.

Every Godot run below was wrapped in `flock /tmp/w137_godot.lock`. Rendered runs: Vulkan Mobile on lavapipe under `xvfb-run -s "-screen 0 844x390x24"`.

## Findings and fixes

### 1. The 126 orphans: FIXED (tests/test_w144_stability.gd S1, S2, S4)
Traced with a probe (`tests/dev_w144_orphans.gd`: the w136 critic probe, foes phase, orphan census after every foe). The census adds up exactly:
- **9 at every boot**: the world events' ring pool (`RoamEvents._marks`, a `RoamMarks` of 2 slots: RoamMarks, Mark0, Mark1 and 6 MeshInstance3D). It was built in `_init` and joined the tree only with its first ring, so in a session with no world event it stayed out of the tree for good and was never freed. At quit it leaked 6 meshes, 6 render instances and their materials (the "6 RID allocations of type Mesh / Instance were leaked" lines of every exit).
- **9 per roster look** (`FoeHuman._protos`): each humanoid look's prototype body (FoeProto, Rig, Skeleton3D, Body, Muzzle, WristL/R, MagWell, MagPouch) was cached as a node tree out of the scene tree. The critic's foes phase builds 13 looks: 13 x 9 = 117. 117 + 9 = **126**, the scorer's number. The comment called it "a bounded cache, not a leak", but nothing ever freed it: it leaked at quit too.

Fixes:
- `RoamMarks`: the slots are built on the first ring (`_ensure_slots`), and an empty pool joins its host at once (`host` setter). No node is out of the tree and an idle pool has no mesh (no draw). `RoamMarks.free_orphan()` and a `NOTIFICATION_PREDELETE` hook in RoamWorld / RoamEvents free a pool that never joined anything.
- `FoeHuman`: the prototype is kept as a `PackedScene` (`_pack`); each enemy body is `instantiate()`d from it instead of `duplicate()`d from a hidden node tree. The meshes, the skin and the materials are still shared (checked), and every node of the body is the same as before (class, name, transform, visibility, mesh, skin, every bone pose: S3).
- Switches for the fail-first runs: `FoeHuman.pack_protos`, `RoamMarks.lazy_slots` (`W144P_OLD=1`).

Proof: S1 boot orphans 0 (old 9); S2 three looks built, orphans 0 -> 0 (old 9 -> 18 -> 27 -> 36); after foes fought and were cleared, orphans 0 (old 45+). The rendered flow probe (`dev_w144_errlog.gd`, below) printed `orphans 0` after every step (save, car, blasts, ABORT TO MENU, CONTINUE, NEW GAME x2). The exit lines "6 RID allocations of type Mesh / Instance leaked" and the six "Leaked instance dependency" warnings are gone from every run.

### 2. "Parameter material is null": PARTLY FIXED, the rest LOCATED (not fixed)
- What it is: the four lines (material_casts_shadows, material_is_animated, material_get_instance_shader_parameters, material_update_dependency, storage_rd/material_storage.cpp 2391-2447) are ONE render instance updated with a material that is already freed. The renderer updates the dirty instances right before it deletes an instance, so the lines come out while a subtree is being freed (a foe cleared, the scene freed, the quit).
- Removed with item 1: the out-of-tree prototypes and ring pools kept render instances, meshes and skeletons alive past the scene tree. Same probe, same 13 roster looks (`dev_w136_critic.gd`, C_PHASES=foes, rendered, 844x390), origin/main vs this branch: orphans 126 -> **0**, "RID allocations of type Instance leaked at exit" 19 -> **0**, Mesh leaked 19 -> **0**, the GeometryInstance PagedAllocator pages at exit -> gone. In that subset neither side logged the material error, so the 44 of the scorer's full probe are not all explained by the leak.
- Measured on this branch (rendered, 844x390): goals touch test **0** (twice: 0 and 0 in the last run), 13-look foes probe **0**, flow probe (save, car, blasts, ABORT, CONTINUE, NEW GAME twice) **4**, w143 blast proof **4**.
- LOCATED, NOT FIXED: `tests/dev_w144_bisect.gd` (the blast-proof moments, then main freed one subtree at a time with queue_free, an OS logger read after each; D_BULK names the level) puts the remaining 4 on freeing **the em:hound boss** (`Main/EnemyManager/Hound`, a StaticBody3D with `scripts/enemies/verb_boss.gd`, 8 nodes); every other EnemyManager child (Operatives, Sentinels, Heavy, Bolts, Marks, Grenades, LensGuard, the fill light) frees cleanly. A second set of 4 came while the rest of main was freed after that. The five em verb bosses (VerbBoss) are the next place to look: its hazard disc (`_hz_mesh`, an ArrayMesh re-committed each wave with a material override) and the shield / skiff meshes are the parts a plain Drone does not have. Engine nodes that own their materials (Label3D with / without outline, hidden, Sprite3D, TextMesh, CPUParticles3D) were each freed alone under the real renderer: 0 errors (`dev_w144_label3d.gd`).
- Tooling left for the next wave: `dev_w144_matnull.gd` (per-frame material census around each error), `dev_w144_bisect.gd` (D_BULK=. / EnemyManager / ...), `dev_w144_errlog.gd` (step-tagged engine errors, D_STEPS), `dev_w144_orphans.gd` (orphan census after each foe / vehicle).
- Note for the bisect: freeing EnemyManager's children while EnemyManager still processes ends in signal 11 (its `_process` calls `marks.refresh` on the freed Marks); the probe disables the parent first. In play EnemyManager and its children always go together, so this is a probe artifact, not a game path.

### 3. Heap-corruption abort at quit after CONTINUE / NEW GAME: NOT REPRODUCED; one shutdown hazard FIXED
- Reproduction attempt: `dev_w144_errlog.gd` with D_STEPS=idle,save,car,blast,abort,continue,blast,abort,deploy,abort,deploy (the score_w140 path: save, ABORT TO MENU, CONTINUE, NEW GAME twice from the title, plus a car and blasts), rendered at 844x390, run under gdb with `GLIBC_TUNABLES=glibc.malloc.check=3` (glibc aborts at the first heap inconsistency): the process **exited normally** (gdb: "exited normally", exit 0). The plain run before it also exited 0. The abort was last reported in W140 (3 of 3 touch probes); W141-W143 scorers did not report it.
- Hazard fixed: `AlienSites` runs its placement search on a WorkerThreadPool task that runs GDScript (started at AlienWorld._ready and by the story card) and nothing waited for it at quit. TerrainMap already documents that a worker running script code while the engine shuts down crashes it. `AlienSites.shutdown()` now waits for the task, called from `AlienWorld._exit_tree`.
- The leaked objects at quit that item 1 removed (out-of-tree nodes with live render instances and skeletons) were the only teardown-order oddity found in the flow; whether they were the W140 abort cannot be proven without a reproduction.

### 4. GOALS list on the map: BUILT (tests/test_w144_goals_touch.gd, real touches)
- A GOALS button at the end of the map's right column (no other button moved). A finger on it opens a panel over the legend (the legend chips hide under it): **NOW** (the line the pause screen says: the campaign step, the contract, or the Mission Board line), the Mission Board's **JOBS** (up to 3 pins), and the 8 **FIRST STEPS** of the first hour with a done count (`scripts/ui/goals_list.gd`):
  FINISH TRAINING, TAKE A JOB FROM THE MISSION BOARD, ENTER A CAR AND DRIVE, DROP 10 VAEL, EARN 1000 CREDITS, VISIT A SHOP, CHART A QUARTER OF THE CITY, OWN A SAFEHOUSE.
- A tap on a row with a place (a job pin, the nearest shop, the nearest vehicle, the nearest safehouse) routes the GPS there and closes the list on the framed route; NOW gives the route back to the mission; a row with no place (DROP 10 VAEL) answers in the panel title ("ANYWHERE, NO PLACE TO GO"). Done steps show a tick and sink to the end.
- Rows are at least 46 real px tall (the touch audit's 44 px): the map's own 64 px buttons are 35 real px on a 390 px phone (an older finding, untouched here).
- Steps without a save field (drove a car, stood at a shop door, opened the list) are kept as `Progress.cine_seen` marks (`goal_<id>`), saved with the rest.

### 5. First-hour flow: BUILT (same test, G1 and G6)
- The GOALS button pulses amber until the list has been opened once (while a first step is open).
- After 25 s of play in a new profile the HUD says once "TAP THE MINIMAP, THEN GOALS: YOUR FIRST STEPS".
- Each time a first step is done by play the HUD says "GOAL DONE  n / 8   NEXT  <the next step>" (an important toast: `Toast.IMPORTANT` has GOAL DONE / FIRST STEPS, so it is never dropped behind a passing line). Both lines are on in the live game only (`MapScreen.goal_announce`, set by Main when not under the test runner) so no existing test sees new toasts.
- Spanish and Hindi strings added for every new line (strings_es_w137 / strings_hi_w137).

## Frames (844x390, Vulkan Mobile, rendered run of tests/test_w144_goals_touch.gd)
- `w144-polish/w144_1_map_goals_pulse.jpg`: the map opened by a finger on the minimap; GOALS pulsing at the bottom of the column.
- `w144-polish/w144_2_goals_open.jpg`: the GOALS list: NOW, the 8 first steps with distances.
- `w144-polish/w144_3_route_to_shop.jpg`: after a finger on VISIT A SHOP: the route line and "ROUTE 100 M ETA 0:15 ON FOOT".
- `w144-polish/w144_4_goal_done_line.jpg`: in the car after a finger on ENTER: the "GOAL DONE 1 / 8 NEXT ..." toast.

## Tests (each under flock; headless unless marked rendered)
| Test | New code | Old code (fail-first) |
|---|---|---|
| tests/test_w144_stability.gd (S1-S5, 29 checks) | PASS 29/29 | `W144P_OLD=1` (FoeHuman.pack_protos=false, RoamMarks.lazy_slots=false): FAIL 6 of 29 (S1 boot orphans 9; S2 9 -> 18 -> 27 -> 36; S4 idle pool orphan, slots built) |
| tests/test_w144_goals_touch.gd (G1-G6, 25 checks, real touches) | PASS headless; PASS rendered 844x390 (frames above), 0 material errors | origin/main 529d7734 (scratch worktree, imported): does not compile (MapScreen has no Goals button, no goal line), FAIL |
| dev_w136_critic.gd foes phase, 13 roster looks, rendered | orphans 0, leaked instances 0, meshes 0 | orphans 126, leaked instances 19, meshes 19 |
| dev_w144_errlog.gd flow (save, car, blasts, ABORT, CONTINUE, NEW GAME x2) under gdb, glibc.malloc.check=3, rendered | exited normally (exit 0), orphans 0 after every step | (the abort was not reproduced on either side) |

Regression (headless, own XDG_DATA_HOME each), all PASS on the new code: test_enemy_look_v3, test_enemy_look_w135, test_critic_w131, test_free_roam_world, test_stability_w137, test_w137_touch_scroll, test_map_screen, test_map_no_freeze, test_menus_map_quality, test_touch_audit_screens (presses the new GOALS button and its rows: no dead button, one tap one press), test_touch_buttons_r7, test_onboarding, test_hud_declutter, test_director_round2_a, test_localisation_complete, test_mission_board, test_alien_world, test_enemy_roster2, test_soak_slope_w137, test_world_hud, test_w137_touch_layout, test_safehouses, test_w143_payoff_touch, test_w143_foe_damage. (test_stability_w137 prints "Nonexistent function 'carve'" script errors and still passes; not looked into.)

## Perf gate
`PERF_CHECK=1 tools/perf_report.sh 0 1 2`: exit 0.
- LOW: total draws 94 / 100, total prims 138052, verdict OK.
- MED: total draws 125, total prims 279099 / 280000, verdict OK. origin/main measured the same day with the same script (`PERF_AIR=0 tools/perf_report.sh 1` in the scratch worktree): total prims **279099**, identical: this branch adds no triangle.
- HIGH: total draws 143, verdict OK.
- Air views LOW / MED / HIGH: RESULT PASS.
No limit was changed. The GOALS panel exists only while the map is open (the game is paused); the ring pools now hold no mesh until their first ring.

## Not done / open
- The heap-corruption abort was not reproduced (see 3); NOT FIXED as such.
- The remaining material error is located (em:hound / VerbBoss free) but not fixed.
- The map's own 64 px buttons are 35 real px on a 390 px phone (under the audit's 44): older than this wave, not changed (the new goal rows are 46 px).
- The goals list does not scroll: on a 390 px phone it shows 12 rows (NOW, 3 jobs, 8 steps fit); more rows drop off the end, done steps first.

## Checker (wave 144)
Reviewed the whole diff against 529d7734 and re-ran everything below under `flock /tmp/w137_godot.lock`, after `tools/import.sh`.

- tests/test_w144_stability.gd: PASS 29/29, 0 material errors. `W144P_OLD=1`: FAIL 6 of 29 (S1 boot orphans 9; S2 9 -> 18 -> 27 -> 36; S4 idle pool an orphan with built slots). The two switches were read against the diff: off, the code path is the old one.
- tests/test_w144_goals_touch.gd: PASS headless and PASS rendered (Vulkan Mobile, 844x390), 0 material errors. With `godot/scripts` checked out from 529d7734 it does not compile (no `goal_announce`, no `goals_last_said`): exit 2.
- Regression, headless, all PASS: test_touch_audit_screens, test_map_screen, test_localisation_complete, test_enemy_look_v3, test_stability_w137, test_free_roam_world, test_alien_world, test_onboarding, test_hud_declutter, test_w143_payoff_touch.
- Perf (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`): LOW, MED and HIGH verdict OK; air views LOW and MED PASS. The run hit the 50 minute job limit during the HIGH air views, so HIGH air was NOT re-checked by the checker (the builder reported it PASS).
  - MED total prims 279099 / 280000 (same as the builder and as main).
  - LOW total draws: 98 and 97 in two runs here, not the 94 the builder wrote. The same script with the scripts of 529d7734 gave 96 in the same hour, and the triangle counts differ between runs too, so this is run-to-run spread of the staged view, not a cost of this branch. It is under the limit of 100 but with 2 to spare, not 6.

Fixed by the checker:
- The first row of the GOALS list had no label on screen (frame 2 showed only "QUANTUM CORES 0 / 6 NEAREST 164 M"; the report called it NOW). The row now reads "NOW:  ..." and a Mission Board row "JOB:  ...". Spanish and Hindi strings added. New check in test_w144_goals_touch.gd (G2, reads the button's text; fails on the builder's commit). Frame `w144_2_goals_open.jpg` re-shot from the rendered run.

Unchanged and still open: the material error on freeing the em:hound boss (4 per flow run), the quit abort (not reproduced), the 35 px map column buttons, no scrolling in the goals list.
