# w149-freedom progress (part 1: snake types, demo mode)

Owner words: demo mode where everything works and can be set, unlimited ammo; snakes as different types for different kinds of weapons and webs.

1. Snake types: `scripts/quantum/snake_species.gd` (bite, rounds, save), `scripts/quantum/snake_webs.gd` + `assets/shaders/snake_web.gdshader` (the eight webs), two new types VENOM and VOID, WEB SHOT (`sv_web`), all verbs and ropes recoloured and biting by type, silhouettes per type in `snake_tendril.gdshader`, flick LEFT on BLAST = ring of all types, flick RIGHT = web shot. Switch off: `W149S_OLD=1`.
2. Demo: `scripts/demo/demo_caps.gd` (CAPABILITIES page), new catalogue groups. In work.

## Second session (25 December)
- Seen in frames and fixed: the webs on the street were black far from the city centre (the web shader left a world position in VERTEX, so the fog was computed for the wrong place); the ring of types was all cyan, now every disc has its type's colour and the one in use glows; a foe bitten by a second type kept the first type's web.
- Demo powers: GRAB took the foe that PULL had just laid at the hero's feet (nothing to lift), YANK COVER aimed once at a car that had gone. Both now look for a target again until the power goes off.
- `SnakeWar.reset()` also ends the webs, poisons and biters. The test runner removes a snake type that an earlier test saved.
- Queue of runs: one lock for five builders, so results come in batches of about 8 minutes.
- REGRESSION found and fixed: the six new tabs (27) wrapped onto nine rows or more on a square or 4:3 screen and left the page no room (`test_demo_god_w124` ran out of time). `DemoPanel._tab_flow` uses the room under CLOSE there; the phone layout is unchanged. The menu also measured every text in every frame (`_fit`); now once.
- `test_touch_audit` fails 5 checks (MORE, BACK, GARAGE) on this branch: the same ones fail on the Wave 148 code this branch starts from; main has the fix (278169ec). Not touched here.
- Perf (`PERF_CHECK=1`, staged and air views): LOW 97 / 100 draws, MED 125 draws and 278,845 / 280,000 triangles, HIGH 143 draws and 382.0k: OK, the same as the base (98 / 125 / -). A web costs one draw and only while one is out.
- Frames: `docs/shots/w149-freedom/`.
- main (Wave 148 finished, 70a1fd30) is merged into the branch; with it `test_touch_audit`, `test_w142_air_fire` and `test_tank_arms_w127` pass here too.
- The new sounds put the audio folder 11 KB over its 27 MB budget: they are shorter now (4 KB under it). The next sound needs room first.
- The aim ring and the hands of a verb also take the type's colour (BLAZE TRAP still had a green ring).
- Flaky, not a clean pass: `test_blast_arsenal` (3 of 5 runs passed; the two others failed different checks, both before the merge of main), `test_w128_open`, `test_swing_w117`, `test_hud_declutter` (failed once each, passed the rerun).

## Part 2: buildings inside and FREE ROAM

Owner words: much better inner buildings; open roam like a full open-world game.

- w149-look merged first (85be6815).
- Rooms: `InteriorDress` (ceiling, walls, floor, table things, a signature piece per kind, same merged meshes), `InteriorPeople` (the street's skinned people in one MultiMesh: actors and patrons who sit, dance, drink, stand), `InteriorDeeds` (USE: sit, watch, dance, drink, heal, rest, clothes, hack, rob, vault, cell, fight, play, lift, car). Six new kinds: office, bank, police, arcade, garage, penthouse. Switch off: `W149R_OLD=1`.
- Looked at before / after for every kind at 844x390 (MED): before, bare dark walls and box people; after, lit ceilings, framed walls, windows, props and textured people.
- FREE ROAM card on the title (`FreeRoam`): same save, no chapter or first job starts by itself, activity screens open. `StreetHappenings`: robbery, gang fight, car chase, crash, witnesses who film and call, hold-ups at walk-in shops. Switch off: `W149H_OLD=1`. Also in the demo (EVENTS page).
- Finger probe `tests/bot_w149_roam.gd` (not a test; about 12 game minutes in two parts): machines, rooms and their USE actions, heat 1 to 5 and away indoors, buying, activities, 12 guns, walking. Left: `p_fighter` moved 3 m on a street (it has no runway there) and the moored jet ski 1 m in 10 s (cause not looked for).
- Getting away: standing in the open near hunters never cools the heat (they see him); distance with no sight, or a building, does.
- Tests changed because content was added (exact counts, not loosened): four title cards (FREE ROAM) in test_title_buttons, test_menu_cut, test_menu_declutter, test_hud_gameplay, test_ui_debt; twenty-two interior types in test_interior_gameplay. test_interior_tasks_ui clears `ig.done` before its leave check (set-up: the nearest checkpoint door was one whose job the test had already done; without the line 3 checks fail).

### Measured (25-26 December)
- Outdoors (staged, `PERF_CHECK=1`): LOW 97 / 100 draws, 155,409 / 160,000 triangles; MED 125 / 140, 273,544 / 280,000; HIGH 143 / 160, 383,912 / 430,000. LOW air views all pass. MED air: 3 views inside budget, but its "ENTER boards a helicopter" check failed in the 3-view subset (cause not looked for); the full MED and HIGH air runs did not finish inside the 10-minute lock.
- Inside, total draws: LOW max 97 (lobby; 6 kinds), MED max 107 (41 kinds, before the last plate change), HIGH max 109 (8 kinds). Triangles max 43k MED, 48k HIGH.
- Tests: the latest run of each of 112 files passes. New: test_w149_rooms (36 s), test_w149_free_roam (35 s); they fail with W149R_OLD=1 and W149H_OLD=1.
- Frames: docs/shots/w149-freedom/rooms_*.jpg, free_roam_low.jpg.
