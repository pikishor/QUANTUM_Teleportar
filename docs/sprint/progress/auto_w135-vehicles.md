# w135-vehicles (done)

agent id aee6da65da88625f5, 609 events, first activity 2026-12-01T14:15:26.264Z, last activity 2026-12-01T16:32:53.769Z

## Final report

I fixed the wave 133 shape change and lifted the blocky models. The real cars themselves were not reworked and nothing reached grade A except the near street cars. No commits or pushes. **Fixed, with the check that proves each.** The check is `godot/tests/test_vehicle_look_w135.gd`. It runs the main scene at 1200x540 on MED with real fingers and reward cards on. It passes 13 of 13 now and fails 10 of 13 on the old code (`W135V_OLD=1 W135C_OLD=1`). 1. **Same shape far / near / driven.** Each of the 12 near traffic kinds is now built from its own car model (`assets/models/cv2_near_kinds.glb`, from `carv2/near.py build_kind_hi`). They are drawn through the one existing HI MultiMesh, which joins only the kinds near the camera (`NearTraffic.joined_kinds`). This keeps the city's MultiMesh family count at its limit of 45. Check: shapes match within 0.15 m (old code: 1.97 m off), and a kerb car walked to by the stick and entered keeps its kind, shape and model. 2. **Blocky "lego" look on tanks, aircraft, boats, bikes, quad and scooter** (`CraftLookW135`): - plate normal map, camouflage and grime made in-house, with no outside source; - armour in matte military colours; - parts no longer glow in the purple or teal glow colour; - edges are bevelled, so sharp 90-degree edges fall from 0.23 to 0.13 of edge length. 3. **Bug found by the finger check:** with the vehicle manager full, ENTER at a kerb car put the hero in a different car 4 m away. `ParkedCars.promote` now frees a slot first. **Grades (log `docs/sprint/progress/w135-vehicles.md`):** - Near street cars: C to A-. - Armour: C to B-. - Aircraft: B-/C to B. - Bikes and quad: C to B-. - Real cars: stay B. - Skiff and rover: C to C+. **Found, not fixed:** - Street cars at 15-42 m are still one stretched sedan shell. - The near paint is a bit lighter than the real car. - The real cars were not remodelled. - Tank and aircraft shapes are unchanged apart from the bevels. - Trains were not audited. **Other tests:** 15 related tests pass. Two had old expectations: I adapted `test_cars_v2`'s file count, and redesigned my code so `test_art_library`'s family cap was not raised. **Files:** - Changed: `vehicle_visual.gd`, `vehicle_craft_models.gd`, `tank_models.gd`, `near_traffic.gd`, `parked_cars.gd`, `carv2/body.py`, `carv2/near.py`, `build_cars_v2.py`, `tests/test_cars_v2.gd`, `docs/HANDOFF.md`. - New: `craft_look_w135.gd`, `prop_nearcar_kind.gdshader`, `cv2_near_kinds.glb`, `craft_panel_*`/`craft_camo`/`craft_grime` PNGs, `make_w135_craft.py`, the test, the audit tool, `dev_w135_tris.gd`. - Contact sheets are in `docs/sprint/review_w135/`. **Perf:** run once. The 30-minute tool limit cut the HIGH airfield step, so I re-ran it alone and it passed. - LOW: 90 total draws, 135k prims, death 108, OK. - MED: 124 total draws, 274k prims, death 140, OK. - HIGH: 141 total draws, 380k prims, death 158, OK. - Airfield views: LOW, MED and HIGH all PASS. No limit raised.

## Last notes of the agent

- 14:22:20 Fast. Let me look at them.
- 15:01:02 Waiting for the remaining test results.
- 15:07:53 Now rework to a single HI node with a runtime-combined mesh of the kinds near (family count stays 45).
- 15:16:23 Meanwhile, update the progress log and HANDOFF.
- 15:26:37 Meanwhile I'll append the HANDOFF section.
- 15:57:05 Waiting for HIGH air.

## Recent steps (last 40)

- 15:06:46 Read the family-count check
- 15:07:52 Find HI candidate usage
- 15:08:18 Single HI node with joined kind meshes
- 15:08:35 Revert per-kind nodes; shader collapse; adapt test
- 15:08:41 Rerun key tests
- 15:09:37 Read HI routing unit test
- 15:09:50 Allow all kinds before first step; cap kinds written
- 15:11:09 Old-mode test and bot usage
- 15:11:43 Look at identity look bot
- 15:11:47 Render in-game hand-over frames new and old
- 15:14:03 Sheet of in-game hand-over
- 15:14:05 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/idsheet.png
- 15:14:15 Rerender after-audit and write review sheets
- 15:16:13 /home/user/QUANTUM_Teleportar/docs/sprint/review_w135/before_after_4m_armour.jpg
- 15:16:17 Check for roam_world.cfg and disk
- 15:16:21 Run the perf gate
- 15:16:32 Update progress log
- 15:16:35 Wait for perf gate
- 15:26:38 Check HANDOFF tail
- 15:26:50 Append HANDOFF section
- 15:26:53 Wait for perf gate result
- 15:26:54 
- 15:26:56 perf gate finish
- 15:26:59 Block until perf output exists
- 15:37:02 
- 15:37:04 Peek perf partial output
- 15:37:08 Wait for air perf part
- 15:47:02 Show air perf so far
- 15:47:06 Wait for perf gate end
- 15:47:08 
- 15:47:10 Wait for the perf summary
- 15:57:04 Check MED/HIGH air progress
- 15:57:08 Wait for HIGH air result
- 16:07:03 Wait on HIGH air output
- 16:16:28 Final perf lines
- 16:16:33 Run HIGH air perf views
- 16:16:37 Wait for HIGH air perf result
- 16:26:31 Wait for HIGH air result output
- 16:32:40 Finalize log; list touched files
- 16:32:53 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- godot/tests/test_vehicle_look_w135.gd
