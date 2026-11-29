# w131-testarea progress log
GOAL: a reachable TEST AREA (weapons range, blast pad, vehicle track, air course, snake course, spawn panel), real art, test tests/test_testarea_w131.gd by real touch.
DONE:
- read docs (ROUND7, PLAN, ROUND6 rules, HANDOFF last sections); surveyed RoamTravel pads, DemoPanel, DemoMenu, BlastTable, PlayerWeapon hits, ArmourSites spawn, snake anchors
- site search (tests/dev_w131_site.gd): no flat land site anywhere (all > 120 m range) -> decision: an ISLAND in the south-west sea, carved by TestAreaData.carve (sea floor -50 there)
NEXT:
- scripts/testarea/test_area_data.gd (TestAreaData: layout, carve, inside), hook in TerrainHeight.height_at
- scripts/testarea/test_area.gd (TestArea node: art built when near, stations, panel UI with Buttons)
- pad "testarea" in RoamData.PAD_DEFS (always known), DemoPanel TOOLS entry, DemoMenu entry
- keep-outs: aliens (CriticW130.alien_may_seed), animals (AirDraws.keep_out), veg, relics
- test tests/test_testarea_w131.gd (W131T_OLD=1 = no test area, must fail), renders via tools/bot.sh
DECISIONS:
- island centre world (-2200, 3150), deck y 1.2; switch W131T_OLD=1 = no test area at all (TestAreaData.on)
TESTS AND PERF:
OPEN PROBLEMS:
- (step 2) scripts/testarea/test_area_data.gd, test_area_art.gd, test_area.gd, assets/shaders/testarea_ground.gdshader; hooks: TerrainHeight.height_at (carve), city.gd (attach), PlayerWeapon._trace_pellet (note_pellet), RoamData pad testarea, DemoPanel TOOLS + DemoMenu entries, keep-outs (CriticW130.alien_may_seed, wildlife spawn point, veg_scatter, anchor_sites)
- tests/test_testarea_w131.gd (part A) PASS 34 checks; W131T_OLD=1 FAIL
- look bot tests/bot_w131_testarea.gd (TA_OUT, TA_ONLY, TA_WEATHER, TA_HOUR)
- tests/test_testarea_w131_b.gd (part B: fast travel, track, tank, heli land, plane, snake) PASS 28; RoamTravel.destinations puts testarea first
- NEXT: art pass (look at frames: ground reads as sand, labels), docs HANDOFF section, perf gate at the end
- build split: geometry on a worker (TestArea._make: arrays + label/collider data), nodes on the main thread (_install; colliders as shape owners of one body); sync when teleporting
- art pass: turf over the deck, darker concrete/dirt, perimeter fence (colliders), control building, grandstand, pits, start line at START_U 0.03 on the straight, jumps at 0.11 / 0.61
- relics keep off the island (RoamData._build_relics: TestAreaData.near)
- test B now also checks a JUMP; both tests PASS
- TouchButtons touch_shield (W131TS_OLD=1 old): test A check fails old (7 shots), passes new
- regression: test_free_roam_world, test_touch_buttons_r7, test_demo_menu, test_play_critic_w112, test_terrain_world, test_alien_world, test_landscape_dressing, test_demo_god_w124 all PASS
- HANDOFF section written; perf gate (PERF_CHECK=1 tools/perf_report.sh 0 1 2) running, log in my scratchpad perf1.log
- PERF (one run, exit 0): LOW draws=72 total=93 death=109 OK; MED 95/126 death 145 prims 274.9k OK; HIGH 111/146 death 162 OK; AIRFIELD LOW/MED/HIGH PASS (HIGH worst heli 143). DONE.
