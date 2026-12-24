# w148-world: districts, music, slow phones, long tests, memory

Branch `w148-world` from 3cd62578. Nothing pushed.

## 1. Life in every district
- `city_district_rows.gd`: five rows in each quarter (SPICE BAZAAR, FORGE ROW, WASH LANE, HALO WALK), 60 to 396 m apart, each with its own gate, its own things over the road (sails, gantries with chains,
  washing lines, halo rings), lit shop rooms with a keeper behind the counter, tables and pairs who talk. They ride in the one StreetDetail mesh: no node, no draw call. Three levels of detail.
- `district_life.gd`: the people (pooled crowd slots, nothing new is drawn), nobody appears in view.
- Frames `w148-world/`: the same spots before (`before_*`) and after on LOW, MED and HIGH, 844 x 390.
- Seen on the frames and fixed: burnt-out back walls; the braces of roll shutters standing in the back wall of rooms; sign letters A, 3 and - with a wrong number of dots.
- Still true: on HIGH the two people nearest the camera are the detailed crowd models (two looks) and stand still while they "talk"; on LOW and MED they gesture.

## 2. Music
Nine tracks (docs/MUSIC.md), one per district and per kind of ride, composed by code. Measured, **not listened to by any person**.
570 older OGG files repacked without changing one decoded sample (1.6 MB), which is what makes room under the unchanged 27 MiB.

## 3. Slow phones
Found with the engine's function profiler (`godot -d --profiling`), not guessed:
- `world_bake.gd`: roads, falls, shore map and the world-map picture were computed again at every start (about 31 s of CPU, partly on a worker thread that ran on into the first minutes of play). The results
  are a 390 KB file now, checked against a fingerprint of the sources; after a change of those sources run `tools/bake_world.sh` (a stale file is not used: the game computes as before).
- Ladders, street doors, opening towers and weapon crates are looked up by cell, not by walking the list of the whole city; far cars on bridges take every third step. The answers are the same
  (`test_w148_cpu.gd` compares them at hundreds of places).

Throttled CPU (LOW+, 12 enemies; `tools/w147_throttled_cpu.sh`; old = `W148B_OLD=1 W148P_OLD=1` of the same code; three pairs, alternating, one after the other on one core):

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
