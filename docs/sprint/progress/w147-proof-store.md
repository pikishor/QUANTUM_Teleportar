# w147-proof-store: phone and store proof (Store 6, Stability 8; score_w146 gap 2)

Branch `worktree-wf_46cede75-6f5-2`. Two sittings: the first stopped at a container restart (its work was committed), the second went on from it.
Every Godot run was under `flock /tmp/w137_godot.lock`. Nothing was deleted from origin/main; no limit was raised; no check was weakened.

## What was found and done

### 1. Frame time under a throttled CPU (a SIMULATION, not a phone)
Tool: `godot/tools/w147_throttled_cpu.sh <out> 1 2 4`. One x86 server core (taskset), then a cgroup CFS quota of 1/2 and 1/4 of that core with a 4 ms period.
The factor is measured, not assumed: a fixed busy loop runs in the same cgroup and its slowdown is printed. The probe is `tests/cpu_probe.gd` (headless, LOW+,
touch layout, 12 aware enemies, the hero walking, `--fixed-fps 30`). It says nothing about an ARM core, heat or the GPU.

Before the hot-spot fixes (`w147-proof-store/throttle_before/throttled_cpu.txt`):

| CPU | busy loop | avg frame | p95 |
|---|---|---|---|
| one free core | x1.00 | 19.9 ms | 42.5 ms |
| half of it | x2.00 | 60.3 ms | 92.0 ms |
| a quarter | x3.96 | 187.7 ms | 276.0 ms |

The frame grows faster than the throttle (x3 at x2, x9.4 at x4): once a frame is longer than its 33 ms the engine runs more physics ticks in the next one.
After the fixes: see "Results" at the end.

### 2. The worst hot spots (found with `tests/dev_w147_script_profile.gd`, a per-script clock round every _process and _physics_process)
A fight frame in the city was 14.7 ms, 12.4 ms of it scripts. Three rows were work for nothing in a street fight:

| script | ms a frame | what it did | fix |
|---|---|---|---|
| `scripts/ui/screen_watchdog.gd` | 0.81 | searched the WHOLE scene tree by name for the TEST menu, twice a frame | the search runs once, and again only when a TestMenu enters the tree or the one found left it |
| `scripts/interiors_gameplay/interior_gameplay.gd` | 1.09 | copied the list of all 2431 doors of the city and towns twice per street scan, 10 scans a second | the copy is kept while it is a copy of the same arrays at the same lengths; the marker sync skips an unchanged list |
| `scripts/ships/ship_world.gd` | 1.14 | placed every ship within 2.6 km on the water every physics tick | a ship beyond 700 m is stepped every sixth tick with the time that passed (at most 0.55 m behind its lane); near ships, the helm and gun ship every tick |

Switch `W147P_OLD=1` gives the old work. `tests/test_w147_hotspots.gd` COUNTS the work (a count does not depend on the machine's load): H1, H3 and H5 fail on the old code.
Not touched (they are the living street, the hero and the fight): ambient_city 1.28 ms, player 1.41 ms.

### 3. The 9 % memory growth of the hour
Found with `tests/dev_w147_mem_probe.gd` (first sitting): the hour's memory steps when a part of the world is first seen and is flat from minute 40. The steps are
far terrain tiles built in the first two minutes of any session (about 18 MB with the hero standing still), the models and textures of what is first met (33 files)
and pools. A second tour of the same far places adds x1.002 to x1.010: no leak. One pool was pure waste: the wildlife pool only ever grew (35 skinned bodies after
one tour of the wilds: 107 nodes, 2.1 MB, kept for the rest of an hour in the city where no animal lives).
Fix: `WildlifeWorld._trim_idle_pool`: with no live animal for 45 s the pooled bodies are freed, three a frame. `W147W_OLD=1` keeps them.
Tests: `tests/test_w147_wildlife_pool.gd` (W3 fails on the old code), `tests/test_w147_memory_tour.gd` (the second tour of three far places adds x1.02 or less,
250 nodes or fewer, no orphan).
Honest limit: most of the 9 % is the cache of a world first seen, which is not a leak and was not removed. The number of the new hour is under "Results".

### 4. The 60-minute first hour in CI with frames
`godot/tools/w147_hour_frames.sh <out>`: the wave 146 hour test on the real renderer (Vulkan Mobile on software Vulkan, 844x390), the render loop on only for
the frames that are saved (title, every 5-minute stamp, every job card, every fourth drive, the end). `.github/workflows/ci.yml` has a job of its own, `first-hour`,
with the same 45-minute limit every test shard has (not raised); it uploads the frames, the timeline, the summary and the log. The ten test shards are unchanged.

### 5. Tablet and Apple store sets, a trailer
`godot/tools/release/store_sets_w147.sh`: play_tablet 2560x1440, apple_6_9 2868x1320, apple_ipad_13 2752x2064, every frame rendered AT that size from the
current game (never an upscale), JPEG quality 92, each checked for size and for being a real picture.
`godot/tools/release/trailer_w147.sh`: `docs/store/trailer/trailer_1280x720.mp4`, 455 moving frames of the real game (seven views, HUD off), 15.2 s, H.264,
no audio. Both come from a software renderer; a machine with a GPU should run the same scripts before upload.
`godot/tests/test_w147_store.gd` checks what is committed (S1 to S7).

### 6. The flaky tests of HANDOFF wave 146
| test | real cause | fix | fail-first proof |
|---|---|---|---|
| `test_w146_enter_room` E6 | the set-up set LIVE traffic cars down side by side round the hero; they drove into each other and blew up (3 of 5 runs) | the held cars are set down as parked cars; a set-up check counts wrecks | the old set-up wrecked its own cars |
| `test_hunters_w130_c` ("8 hunting before, 8 after", "hp lost 1346") | the test sets `Game.heat = 0` in a fight; the street still runs from it and a citizen within 20 m calls the patrol (`NpcLife._try_call`, 30 % a scan, heat + 0.08). Heat above 0: the hunters hunt on, as the game should. Which scan rolls the call depends on the frames | the lib's `heat_gone()` holds the heat at 0 (TestMode.no_heat) until `heat_on()`; the checks are unchanged; a new set-up check says the heat stayed 0 | `tests/test_w147_hunters_call.gd`: C2 and C3 fail with `W147H_OLD=1` |
| `test_hunters_w130_c` ("no hunter stood stuck") | NOT found. Not seen here in this wave | none | none |
| `test_slice_life` ("a near car is driving by") | the check looked at ONE tick; at a red phase of the junction no car within 50 m is above 4 m/s though the street is alive (2 to 9 driving, 31 to 42 standing) | the street is ticked on, at most 40 game s (more than a cycle of the lights), until a car drives by; same car, speed, lane and distance | the wait is printed |
| `test_w137_vehicles_b` #17 | the bus is the test's own target but an ordinary car to the streaming: with the pool over its cap `_trim_to_cap` recycled it (the farthest car nothing keeps) about when the helicopter reached it | the test holds its target (`hold` meta, as a mission does); a set-up check says the bus was not recycled | `W147_B17_OLD=1` |
| `test_popin_forest_w134`, `_b` | see "Results" | | |
| `test_full_quick` time-out | see "Results" | | |

### 7. Audio
- `Sfx._step_variety` compared a 32-bit `pitch_scale` with a 64-bit `pow()`: unequal on every frame of any mood off pitch 0, so seven players had their pitch
  written 60 times a second. Compared with `is_equal_approx` now; the players are written only while the pitch moves. `tests/test_w147_pitch_idle.gd`.
- `tests/test_audio.gd` cast OGG one-shots to WAV (SCRIPT ERROR); it decodes them now.


## Results (third sitting)

- **Store sets**: `docs/store/screenshots/apple_6_9` (8 frames, 2868x1320) and `apple_ipad_13` (8 frames, 2752x2064) committed beside `play_tablet`.
- **Hour with frames**: the committed `hour/` run PASSES 11 of 11 (F8 steady state 661.6 -> 663.1 MB). NOT stable: of 4 rendered runs on this code F8 (limit x1.03 from minute 40)
  passed twice (x1.024, x1.002) and failed twice (x1.034, x1.039). Cause not found; no limit changed. The CI job `first-hour` can therefore go red.
- **Memory**: whole hour x1.05 to x1.07 in these runs (wave 146 score: x1.09). Only the idle wildlife pool was removed; the rest is first-sight cache.
- **Throttled CPU** (simulation; `throttle/throttled_cpu.txt`, `throttle/ab_base_vs_new.txt`): the machine is shared, so single runs vary by 25 %. Back to back, origin/main
  against this branch: x1 39.3 and 48.8 ms against 32.5; x4 219.5 and 224.0 ms against 163.3. Only one branch run in the pair; the second did not finish.
  A quarter of a core is still far over 33 ms: the low-end frame is NOT fixed.
- **Forest pop-in**: the warm pass first evicted cells a refill still wanted (MED: 163 plants popped); it now only forgets another place (> 1200 m). MED driving / flying
  pops, runs in turn: origin/main 2/41, 4/32, 72/33; `W147V_OLD=1` 1/0, 140/88; branch 16/0, 0/0, 99/2. Flying is much better; MED driving is still FLAKY.
- **test_full_quick**: NOT fixed. On origin/main the run passes with a long time limit and times out at the 140 s cap on this machine. A split in two halves was tried and
  taken back: the first half alone fails the node-growth limit. The weapons group is 68 of its 135 s.
- **test_stability_w137**: hundreds of `Nonexistent function 'carve'` SCRIPT ERRORs while passing, on origin/main too (386 lines): not from this branch, not fixed.
- **PERF_CHECK=1 perf_report.sh 0 1 2**: no OVER line (LOW total draws 98 staged, MED 273807 triangles).
- **Test batch**: 109 files round the touched systems, all pass except those named above; `controls_w118` and `touch_audit` failed once and passed when run again
  beside origin/main.
- **Last check of the final code**: `test_w147_store` PASS, `test_w147_veg_warm` PASS, `test_w147_memory_tour` PASS, `test_popin_forest_w134` (LOW) FAILED once
  in the driving part (it passed in the run before it): the LOW pop-in is not stable either.
- **test_combat_feel**: times out at the 60 s default on origin/main and on this branch alike (2 runs of base, 1 of the branch): not from this branch, not fixed.

## Checker (fourth sitting)

**Fail-first runs, every new test to the end, new code / old code switch:** hotspots PASS / H1 H3 H5 fail; hunters_call PASS / C2 C3 fail; pitch_idle PASS / P2 P3 fail;
veg_warm PASS / V2 V4 V5 fail; wildlife_pool PASS / W3 fails (W5 too: the old pool is still full). `memory_tour` and `store` PASS (guards, no old switch).
`test_w146_enter_room` with `W147_E6_OLD=1` passed in the one run made here (the old set-up is a flake, not a certain failure). audio, slice_life, vehicles_b, hunters_w130_c,
the first-hour slice, doors, ships, gunship, settlements: PASS, 0 script errors.

**Fixed here**
1. A far ship that came into sight could stand up to five ticks at the place of its last step (the new far step). It steps on the tick that shows it. H8 (fails without it).
2. **Forest pop-in, the real cause.** The warm pass was not enough: one grass cell cost 111 to 137 ms, nearly all ground samples for tufts that then did not stand, and a car at
   60 km/h meets as many cells as the one thread can make. The refills fell behind, reached further ahead because they were late, and fell further behind.
   - `VegScatter.cell` looks at the spot's roll before its ground, and asks for the slope only near steep ground: x0.42 of the time, 765 cells and 34236 plants the same
     float for float (`tests/test_w147_veg_gate.gd`, G2 fails with `W147G_OLD=1`).
   - ENTER moved the hero 3 m into the seat in one frame; it was read as speed and the start refill reached 76 m sideways (175 useless cells, 1.9 s). V5.
   - The warm pass makes its cells in the order a refill wants them.
   - Slowest refill while driving, MED: 1.6 to 2.0 s before, 0.19 to 0.51 s now, no cell made in it.

| run (alone on the machine) | LOW driving pops | MED driving pops | MED flying pops |
|---|---|---|---|
| `W147V_OLD=1` | 2, 6, 2, 28 | 75, 309, 3 | 0, 0, 0 |
| the builder's code | 0, 0, 0, 0 | 0, 5, 10 | 0, 0, 0 |
| cheaper cells and the new order | 0, 0, 0 | 0, 0, 0, 1, 0 | 2, 0, 0, 0, 0 |
| and the seat fix (final) | 0, 0, 0 | 0, 0, 0, 0, 0 | 0, 0, 5, 0, 0 |

   Still open: MED flying shows 2 to 5 small ground plants at one place (about -2640, -408) in 2 of 10 runs, with no slow refill: another cause, not found.

**Last checks of the final code:** `PERF_CHECK=1 perf_report.sh 0 1 2` exit 0, all views OK (total draws LOW 96, MED 125, HIGH 143; MED 273807 triangles; the airfield
views pass on all tiers). landscape_dressing, outskirts_sites, popin_turns_w135, w127_critic and world_look_w136 PASS.

**The hour with frames, one more run on the final code:** PASS 11 of 11, 1989 s of wall time, 53 frames, 20 jobs, F8 x1.002 (minute 40 to 60), whole hour x1.05. In all 3 of 5
rendered runs passed F8. A likely reason for the two failures (not proven: their timelines are gone): memory makes ONE step of 15 to 21 MB (x1.02 to x1.03) when the round first goes
out past the city edge, at minute 25 in the committed run and minute 20 in this one, and is flat after it. The round is random; when that first trip falls after minute 40
the step lands inside F8's window. The limit and the test are unchanged, so the CI job can still go red.
