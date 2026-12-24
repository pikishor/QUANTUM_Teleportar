# w148-world: districts, music, slow phones, long tests, memory

Branch `w148-world` from 3cd62578. Nothing pushed.

## 1. Life in every district
- `city_district_rows.gd`: five rows in each quarter (SPICE BAZAAR, FORGE ROW, WASH LANE, HALO WALK), 60 to 396 m apart, each with its own gate, its own things over the road (sails, gantries with chains,
  washing lines, halo rings), lit shop rooms with a keeper behind the counter, tables and pairs who talk. They ride in the one StreetDetail mesh: no node, no draw call. Three levels of detail.
- `district_life.gd`: the people (pooled crowd slots, nothing new is drawn), nobody appears in view.
- Frames `w148-world/`: the same spots before (`before_*`) and after on LOW, MED and HIGH, 844 x 390.
- Seen on the frames and fixed: burnt-out back walls; the braces of roll shutters standing in the back wall of rooms; sign letters A, 3 and - with a wrong number of dots.
- (Fixed by the checker, below) on MED and HIGH the two people nearest the camera were the detailed 3D actors (two looks) and stood still while they "talk".

## 2. Music
Nine tracks (docs/MUSIC.md), one per district and per kind of ride, composed by code. Measured, **not listened to by any person**.
570 older OGG files repacked without changing one decoded sample (1.6 MB), which is what makes room under the unchanged 27 MiB.

## 3. Slow phones
Found with the engine's function profiler (`godot -d --profiling`), not guessed:
- `world_bake.gd`: roads, falls, shore map and the world-map picture were computed again at every start (about 31 s of CPU, partly on a worker thread that ran on into the first minutes of play). The results
  are a 390 KB file now, checked against a fingerprint of the sources; after a change of those sources run `tools/bake_world.sh` (a stale file is not used: the game computes as before).
- Ladders, street doors, opening towers and weapon crates are looked up by cell, not by walking the list of the whole city; far cars on bridges take every third step. The answers are the same
  (`test_w148_cpu.gd` compares them at hundreds of places).

Throttled CPU (LOW+, 12 enemies; `tools/w147_throttled_cpu.sh`; old = `W148B_OLD=1 W148P_OLD=1` of the same code; three pairs, alternating, one after the other on one core; `w148-world/throttled_pairs.txt`):

| | new | old |
|---|---|---|
| x1, mean frame | 14.8 / 14.4 / 20.9 ms | 26.1 / 31.0 / 40.8 ms |
| x4 (busy loop measured), mean frame | 81.0 (x4.3) / 88.4 (x4.5) / 97.7 (x2.6) ms | 139.9 (x4.5) / 157.8 (x4.4) / 154.9 (x2.8) ms |
| x4, 95 % | 172 / 168 / 196 ms | 188 / 220 / 220 ms |

About 40 % less in the mean. The slow frames gained less, and x4 is still 11 to 12 frames a second: a slow phone is NOT smooth. The probe starts right after loading, so a part of the old number is the worker
that drew the world map in the first minutes. In the profile nothing stands out any more (the biggest function is under 0.2 ms); more needs moving systems out of GDScript. It is a simulation, no phone was used.

## 4. Long tests
- The bake takes the start of every test that loads the city down.
- `test_full_quick` (184 s here before) is two files with the same bot, seed, limits and checks: 90 s and 118 s here on the shared machine (about 0.55 of that on CI by wave 147's ratio).
- `test_critic_w133` (128 s on CI) is a file per tier: 50 s and 44 s here.
- Not split: `test_mission_audit` (its bot stops itself at 112 s), `test_floors_w121` (126 s here), `test_lifts_w121` (118 s), `test_flight_cost_w116` (109 s), `test_snake_traversal` (108 s).

## 5. The hour's memory check
Measured, not guessed (`tests/dev_w148_mem_step.gd`): it is no leak, it is ONE step at the first trip out of the city: the landscape and the vegetation kit, their textures, and 250 to 350 collider nodes of the
outer city that stayed for good. When that trip falls after minute 40 the check goes red. Changes:
- the landscape and the vegetation wake after 90 s of play in the city, in small steps, not on the first trip;
- the outer city's colliders are shape owners of one body a block (a node a box before), and spare bodies are freed after 45 s;
- `test_w148_memory_step.gd` (old code fails M1, M3, M4, M5).
Rendered probe at LOW: the first trip adds 4.4 MB (8.3 before).

The hour with frames, two runs (`hour1_timeline.txt`, `hour2_timeline.txt`; the first trip out is a dice roll):
- run 1, BEFORE the colliders lost their nodes: the worst case, the first trip in minute 56 to 60. Memory 676.3 -> 694.7 MB (x1.027, inside x1.03), nodes 4251 -> 4838 (x1.14, over x1.10): F8 FAILED on the nodes.
- run 2, final world code: PASS 11 of 11, memory x1.005, nodes x1.006; its first trip (minute 25 to 30) made 13.6 MB (x1.020) and 467 nodes (x1.12 against minute 25, x1.08 against the 40-minute stamp).
So a trip that falls into F8's window stays inside the memory limit with about 1 % to spare; the node limit is the tight one, and can still be crossed on a bad roll. No limit was changed.
The home level went UP: 664 to 667 MB at minute 5 against 627 to 634 before; the geometry of the 20 rows is 11 MB of that (measured with `W148W_OLD=1`), the rest was not found.

## 6. Perf gate (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`, exit 0, airfield views included)
| tier | total draws | triangles | before (wave 147) |
|---|---|---|---|
| LOW | 98 / 100 | 152,650 / 160,000 | 98 |
| MED | 125 | 276,175 / 280,000 | 273,863 |
| HIGH | 143 | 378,767 | |
The first version was OVER (LOW 164,489, MED 288,194). Paid for by: sign letters in fewer rectangles (the same dots, half the triangles), a row seen from another avenue is its gates only, full detail only in the 18 m
stretch near the camera.

## Open
- A slow phone (x4) still has 81 to 98 ms a frame on average and 170 to 200 ms in the slow ones.
- `test_full_quick_weapons` takes 111 to 118 s here on the shared machine; a further split by weapon broke the bot's node-growth limit when it was tried.
- The music has no human ear on it yet.
- After a change of the road, river, terrain or map sources: `tools/bake_world.sh`, or the start is slow again (`test_w148_world_bake.gd` says so).

## Checker
- Fixed: MED and HIGH turned the people who talk or keep a shop into 3D actors (two looks, arms down, no gesture): 7 of 13 in the test's street. `AmbientCrowd.is_posed` keeps them in the crowd (D10).
- Fixed: on LOW the gate signs lost strokes ("SPICE 3AZAFR", "HALO WALK" without its bars). Every letter rectangle is drawn 0.14 dot wider; no triangle more (D11). Frames `checker_*.jpg`.
- Old code: each new test fails (rows 9 of 11 with `W148W_OLD=1`, cpu 5 of 10, memory 4 of 7, music 8 of 13, bake B2); D10 and D11 fail on the builder's scripts.
- Perf gate after the fixes: exit 0. LOW 96 draws / 147,530 triangles, MED 125 / 276,175, HIGH 143 / 378,767.
- Frames seen and still weak: the shop rooms are flat and sparse close up (the arcade most of all); from the avenue a row is small beyond its gate.
- Fixed: `test_full_quick_weapons` and `test_critic_w133_med` ran under the runner's 60 s default (an inherited TIMEOUT_SECONDS is not in a script's constant map); the weapons half timed out. A half now says
  `INHERITS_TIMEOUT` (tests/runner.gd). The weapons half also repeated the interiors, tier changes and death of the first half and then passed 140 s here; it skips them now.
- Times here: full_quick 95 s, full_quick_weapons 101 s with the machine nearly idle, both above the 70 s aim; the weapons half timed out once at 140 s while other agents were running.
- `test_w146_first_hour` passes too. The full suite and CI were not run; the hour memory run was not repeated.
