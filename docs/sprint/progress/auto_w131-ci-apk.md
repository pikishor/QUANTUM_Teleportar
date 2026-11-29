# w131-ci-apk (done)

agent id a152f62eb77d038ce, 306 events, first activity 2026-11-29T16:51:22.743Z, last activity 2026-11-29T19:31:44.298Z

## Final report

GREEN 0bc045f APK https://github.com/pikishor/QUANTUM_Teleportar/actions/runs/46300350509 ARTIFACT 15325953057 321361857 CI run 46296982695 on 0bc045f passed: all 9 jobs green. The android.yml build then succeeded on main. Its artifact is android-debug-apk, 321361857 bytes, not expired. After that I pushed one notes-only commit, c1e16b7 [skip ci], on top. The red tests, and the cause and fix for each. Every fix can be switched off with W131CI_OLD=1 (that switch covers the round 2 game fixes; the round 1 leak fixes have no switch). No check was weakened, no limit raised and nothing was skipped. **Round 1** (CI 46286247437 on 824d1a9, shard 0): `test_soak_quick` failed both attempts with "orphans grew from 57 to 70 (limit 69)". - It failed here too, 1 of 4 runs on HEAD with the DejaVu fonts.conf. A temporary probe listed the orphans at each checkpoint: 6 new beam meshes per round, plus one stray `tank_aa` node. - Cause 1, a real leak: `ContractVisuals._build_marker` and `Missions` used `MissionVisuals.make_beam(...)/make_halo(...).material_override` and never freed the node. ContractVisuals left 6 per instance, and a new one is built per new game. This is the "6 per round" noted as open since wave 106. - Cause 2: `VehicleCraftModels.build` left its unused root node behind for ltank, apc, artillery and aatank. - Fix: new `MissionVisuals.beam_material` / `halo_material` take the material and free the node, and `root.free()` now runs before `build_tank`. - Result: orphans stay flat at 9 (they were 57 rising to 69 or 70). - Commit b49ec79. **Round 2** (CI 46290769667 on b49ec79): - **`test_critic_w131_b`** (shard 2, both attempts): "START then a finger on FIRE ... 0 hits". It failed 1 of 4 runs here. - Cause, in the game: on START, `TestArea._aim_at_first` worked out the aim from where the camera stood before turning. The camera circles the hero, so after the turn the crosshair sat about 1 m beside the 10 m plate. - Fix: `CameraRig.aim_at`, which aims from the camera's resting position. - Result: 3 to 12 hits of 15 in 5 of 5 runs (old code: 0 to 3). - **`test_hunters_w130_c`** (shard 1): attempt 2 said "no hunter stood stuck" (a striker and a sentinel at (-191, -119)); attempt 1 failed a different check, with one hunter still within 45 m. - It passed 5 of 5 runs here, so the runner failure itself was never reproduced. I traced the mechanism instead. - Cause: the stuck kinds are flying drones, and drones have no blocked-walker watchdog (operatives do, `_unstick`). Out of sight they fly straight at the hero or the search point, and `Drone._step` stops them dead against a building wall they hit head on. - Probe (temporary, deleted): drones placed behind buildings around the hero. Old code: 5 of 22 and 2 of 15 stayed pinned for 10 s. - Fix: `Drone._drone_unstick`. After 0.8 s blocked, a drone slides along the wall for 1.8 s; this covers the kamikaze strikers too. With it, 0 of 16 pinned in two runs. - I fixed only the drone part. Nothing is known about ...

## Last notes of the agent

- 16:51:42 Write the notes file start, then wait with Monitor.
- 17:35:37 Now the fixes.
- 17:38:38 Now notes, HANDOFF section, commit, push.
- 18:44:38 Write notes, commit, push.
- 19:20:30 Green. Collect flaky annotations and dispatch android.yml.
- 19:31:16 Record the green result as a docs-only commit.

## Recent steps (last 40)

- 18:28:44 Remove debug, re-run hunters test x3
- 18:30:10 Fix comment; read hunters stuck check
- 18:30:13 Read hunters_w130_c test
- 18:30:19 Read stuck detection
- 18:30:30 Run hunters test 6x under parallel load
- 18:33:02 Fetch shard 1 job log and search hunters output
- 18:33:07 Read first attempt output
- 18:33:16 Find hunter search logic
- 18:33:20 Read search movement and target
- 18:33:25 Find enemy obstacle handling
- 18:33:28 Read unstick logic
- 18:33:37 Look up striker and sentinel types
- 18:33:43 Read drone aware movement and step
- 18:33:59 Check limits and unstick constants
- 18:34:04 Find spawn and helpers for a probe
- 18:34:09 Read building_rects and lib setup
- 18:34:23 Probe drones behind buildings
- 18:35:38 Check who calls Drone._think_aware
- 18:35:50 Add drone blocked-walker watchdog
- 18:35:54 Read activate
- 18:36:00 Probe new vs old drone behaviour
- 18:37:19 Probe pinned drones new vs old, twice
- 18:38:51 Inspect remaining pinned drones
- 18:39:05 Include kamikaze drones, re-probe
- 18:40:21 Run regression tests batch 1
- 18:41:38 Run regression tests batch 2
- 18:43:12 Run regression tests batch 3
- 18:44:55 Notes, commit round 2 fixes, push
- 18:45:02 Find round 3 CI run
- 18:45:32 Wait in background for CI round 3
- 18:45:35 Block up to ~10 min for CI round 3
- 18:55:14 Block up to ~10 min more for CI round 3
- 19:04:53 Block up to ~10 min more for CI round 3
- 19:14:31 Block up to ~10 min more for CI round 3
- 19:20:32 Read round 3 flaky notes, dispatch Android build
- 19:21:00 Wait in background for Android build
- 19:21:04 Block up to ~10 min for Android build
- 19:30:44 Block up to ~10 min more for Android build
- 19:31:22 Commit green result notes, push
- 19:31:44 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
