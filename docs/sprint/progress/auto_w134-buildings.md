# w134-buildings (done)

agent id a80bcf8660a3a1158, 541 events, first activity 2026-11-30T19:24:57.026Z, last activity 2026-11-30T22:18:57.835Z

## Final report

w134-buildings report (log: docs/sprint/progress/w134-buildings.md) Why the owner sees one room: a census probe (tests/dev_w134_census.gd) shows every lot has a glowing USE door that fades into one room. The 947 walk-in towers from wave 121 kept that door on their other face, and the 1124 setback lots only had the USE room. FIXED (switch W134_OLD=1 turns all of it off): - Walk-in buildings: their glowing USE door is moved onto the street door you walk through. There is no USE prompt there, and the campaign, map, rumours and doors_of skip these doors. The old door spot keeps its shop front with a lit window and no fake door. - Offset buildings on core blocks can be walked into through their lower body: floors on the facade lines, stairs and lift, and a roof terrace. Only the lower part's collider is switched off. 14 lots so far. - Two new kinds: warehouse (racks and crates for cover) and shop with flats above (counter, shelves, cooler, flats upstairs). - Armed men on a floor chosen per building (any floor, the old top-floor group is kept). Health or energy packs on about half the floors. - Inner walls and furniture now stop enemies and their shots, so cover works. One foe had hidden inside the stairwell wall. - Ladders: one on every roof stair house, and on offset buildings one up each upper part. Walking into the top of a ladder now climbs down it, with a gap in the roof wall there. CHECK tests/test_buildings_w134.gd, 14 checks, phone 844x390, real fingers, reward cards on: - glowing door, walk in by the stick, every floor 1-4, a kill with FIRE on floor 1 (not the top floor) - stair house onto the terrace, ladder up and back down, all flights down and out the door - Result: PASS on 4 runs. With W134_OLD=1 it fails 12 of 14; the 2 that still pass are the building-pick setup check and "never under a floor". - Frames (tests/bot_w134_buildings.gd, 1200x540, LOW) looked at: each floor, stairwell, terrace, ladder, upper roof, warehouse, both door spots. Related tests: all PASS after fixes, except test_integration (times out at 120 s here with and without W134_OLD=1; node count 3142 of 7000). NOT FIXED: 66 core offset lots whose upper part sits over the stair corner, 1012 outer-district lots and the stepped/tiered/landmark/podium classes (none qualified) still use the one-room USE door. Ladder covers a facade window. Room walls stop enemies only on floors built near the hero. Files: scripts/interiors/tower_floors.gd, scripts/interiors_gameplay/interior_gameplay.gd, scripts/world/city.gd, street_detail.gd, roof_parapets.gd, tower_lift.gd, scripts/player/traversal.gd, scripts/enemies/drone.gd, enemy_manager.gd, scripts/missions/campaign_runner.gd, scripts/ui/map_screen.gd; tests/test_buildings_w134.gd, bot_w134_buildings.gd, dev_w134_census.gd. PERF (2 runs, machine shared and loaded): - LOW OK: draws 71, death 109 - MED OK: draws 93, death 140, 264k triangles - HIGH: NO_RESULT both runs (Godot killed for memory at 4.5 GB) - Airfield LOW over: heli 122...

## Last notes of the agent

- 19:33:27 Now the people/foes/loot part.

## Recent steps (last 40)

- 20:40:25 Check machine load and integration last steps
- 20:40:32 Compare integration progress old vs new under same load
- 20:42:43 Run the perf gate once
- 20:42:49 Remove ray debug from test, log
- 20:42:54 Wait for perf gate to finish
- 20:42:59 Check perf progress
- 20:43:03 Wait for perf log output
- 20:44:52 Wait for perf gate completion
- 20:54:56 Check perf results so far
- 20:55:00 Diagnose MED/HIGH perf runs
- 20:55:04 Read MED/HIGH bot output lines
- 20:55:13 Read storefronts function
- 20:55:24 Keep storefront dressing at moved tower doors
- 20:55:37 Render old door spot and walk-in door
- 21:02:20 Check bot log
- 21:02:26 Pick nearest moved door in bot
- 21:02:31 Rerun front views
- 21:08:53 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/f1/15_old_use_spot_159.png
- 21:08:54 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/f1/16_walkin_door_159.png
- 21:09:09 Keep displays off the walk-in door, re-render
- 21:15:53 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/f1/15_old_use_spot_159.png
- 21:16:01 Run the final perf gate
- 21:16:07 Log and wait for perf run 2
- 21:26:13 perf run 2 result lines
- 21:26:17 Wait for perf run 2 completion
- 21:26:21 Wait for full perf output
- 21:36:27 Look for HIGH tier failure clues
- 21:36:32 Wait for perf command to finish
- 21:36:36 perf command finished
- 21:36:39 Block until perf output arrives
- 21:46:44 See airfield perf lines
- 21:46:48 Find the over-budget airfield views
- 21:46:55 Wait for perf gate completion
- 21:57:00 Check perf2 progress
- 21:57:05 Wait for AIR tier 2 verdict
- 22:07:10 Keep waiting for AIR tier 2 verdict
- 22:17:16 Stop waiter loops and check perf leftovers
- 22:17:23 Final rerun of the new test and seal test
- 22:18:44 Final log update
- 22:18:57 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- godot/tests/test_buildings_w134.gd
