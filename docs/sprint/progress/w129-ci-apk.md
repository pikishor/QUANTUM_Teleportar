# w129-ci-apk: CI watch and phone APK for wave 129

## Round 1 (CI 46156924965 on 636d5ab)
- Green: Three.js, Unreal, visual QA, shards 0, 3, 4, 5. Red: shard 1 and shard 2.
- Shard 2 FAIL (both attempts): `test_floors_w121` "no leak after 10 entries: nodes +7 (+8 on the retry), objects +34, the building's own collider back on".
  The per-node diff the test prints named it: `leak: /root/FX/BlastFx +1`, its MultiMeshInstance3D, 6 MeshInstance3D and the CanvasLayer (+2): 10 nodes.
- Shard 1 FAIL (both attempts): `test_tankmis_w129_b` "[old fails] tank_convoy: a finger player finishes it by normal play in 263 game s (budget 260; state active)".
  Both attempts: the hero's tank stood at exactly (-309, -106) from game second ~60 to the end, the convoy waited "WAITING FOR YOU 111 M".
- No test passed only on a retry in this run.

### test_floors_w121: REAL CAUSE in wave 129 (BlastFx built mid-play by the first car exhaust)
- Wave 129's MachAnim (car exhaust, track dust, wash) puts its puffs into BlastFx's cloud. BlastFx was built on FIRST USE (`BlastFx.shared()`), so the first car to blow
  exhaust near the camera built the cloud MultiMesh, 6 dome / column meshes and the flash layer in one frame during play (a hitch), and when that happened inside the
  tower test's 10-entry window it counted as a 10-node tower leak. REPRODUCED locally (DejaVu fonts.conf): nodes +9 with the same BlastFx lines.
- FIX: `MachAnim.prewarm()` from the end of `City._ready`: the shared node is built with the world (freed with it, the integrator's `fx_free_with_game` connection).
  All its parts start hidden with processing off (no draw). Switch `W129CI_OLD=1` = built on first use, as before.
- After: test_floors_w121 PASS x2 (the leak window shows no node change), test_integration (freeing the game leaves no nodes), test_machanim_w129, test_blastfx_w128,
  test_blast_table, test_vfx, test_vfx_pass2, test_perf_debt PASS.

### test_tankmis_w129_b: BOT DEFECT (the finger bot never backed off in short drive slices)
- `_drive_to`'s stuck watch was local to one call with a 3 s window, but escort() / close_in() drive in 2 to 2.5 s slices: it could never fire. On the runner the tank,
  back from pulling out beside a truck (shoot(): a truck in the line of fire), drove nose-first into a sidewalk prop. A probe found it: `PropCollider3` at (-309, -111),
  1 m past the road edge (road -330..-310). The bot pressed forward for 200 game s.
- Reproduced by putting the tank where the runner left it (-309, -106) and driving 2 s slices at the escort goal: stuck forever, 0 back-offs. With the watch kept across
  slices but the old back-off (reverse, then straight at the goal again) it hit the same post every time (9 back-offs, no progress).
- FIX (tests/tankmis_w129_bot.gd): the stuck watch keeps its clock across drive slices (reset after a pause of more than 1 s), and `_unstick` backs off 1.5 s then drives
  2 s to a point 6 m to the goal's side and 3 m ahead, as a player steers round a post. Probe: free after one back-off, 4 of 4 times.
- Found under a 3-test local load: the bot fired 20 times into a wall (hp 279 -> 279) from beside a building, turret 0.10 rad off the target: the gun lays on what the
  camera's sight ray hits, and that ray met a near wall. shoot() now drives on towards the target (close_in) when the gun is still more than 0.05 rad off after 5 s,
  instead of firing blind. Normal shots are 0.005 to 0.025 off.
- After: convoy PASS 6 of 6 (79-89 game s, 3 at once with the battle / artillery files), one run used a back-off and caught up; test_tankmis_w129 PASS 3 of 3,
  test_tankmis_w129_c PASS 2 of 2. The game itself is unchanged by this part (bot only), the budget (260 s) is unchanged.
- Perf gate after the fix (PERF_CHECK=1 tools/perf_report.sh 0 1 2): exit 0, every verdict OK, AIRFIELD PASS on all three tiers; LOW draws=72 total=93 death=104, MED 95/126/142, HIGH 111/146/157. LOW with W129CI_OLD=1: draws=71 total=92 (the staged count moves 1 to 3 draws run to run with streaming; the prewarmed pools are hidden).
- Local only, under a 3-test load: test_machanim_w129 "a finger on ENTER boards the FALCO FIGHTER" failed once; 3 of 3 alone PASS (also with W129CI_OLD=1), passed on the runner.
