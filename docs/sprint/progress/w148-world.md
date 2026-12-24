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
