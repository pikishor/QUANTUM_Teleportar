# w137-world progress log

GOAL: fix every finding of `docs/sprint/audit_w137/world.md` (open world: streaming, walk-in buildings, doors, the teleport, day / night, weather, city events, falling through the ground). Real fixes in game code, each with a check that fails on the old code.

Switch: `W137W_OLD=1` = the wave 136 behaviour (every fix of this log off; `WorldW137.on`, scripts/world/world_w137.gd). `W137W_SKIP=a,b` switches single fixes off (marker, indoor, roof, events, fall, hour, outer, memory, vendor).

Checks (all the real main scene at the phone's 844x390 with REAL fingers through tests/w137_world_lib.gd, except test_events_w137 which is records only):

| check | NEW | W137W_OLD=1 |
|---|---|---|
| tests/test_towers_w137.gd | PASS 17 of 17 | FAIL 6 of 14 |
| tests/test_towers_w137_b.gd | PASS 13 of 13 | FAIL 10 of 13 |
| tests/test_world_w137.gd | PASS 18 of 18 | FAIL 7 of 18 |
| tests/test_world_w137_b.gd | PASS 19 of 19 | FAIL 9 of 12 |
| tests/test_world_w137_c.gd | PASS 12 of 12 | FAIL 6 of 12 |
| tests/test_events_w137.gd | PASS 21 of 21 | FAIL 15 of 20 |

## Findings

| # | Severity | Finding | Result |
|---|---|---|---|
| 1 | broken | 876 of 972 walk-in buildings cannot be entered (the outer district's solid box stays in the doorway) | FIXED (test_towers_w137: "the stick walks him in through the street door" x 5, "60 m away it is a solid building again" x 5) |
| 2 | broken | The teleport marker survives a door | FIXED (test_world_w137: "the street marker did not come through the door", "QUANTUM TELEPORT in the room keeps him in the room", "the room marker did not come out through the door", "QUANTUM TELEPORT on the street keeps him at the door") |
| 3 | broken | Weather keeps cycling inside a USE room, a stale rain value comes back on exit | FIXED (test_world_w137: "no rain in the room while the storm goes on outside", "outside the storm's rain is back at once") |
| 4 | poor | Real multi-floor buildings are only about 4.5 % of the city | FIXED (test_towers_w137: "at least half of the city's doors lead into a building that can be walked into": 1237 of 2130 = 58.1 %, it was 96 = 4.5 %) |
| 5 | poor | City events end with no message; the race starts without the player, no start line, checkpoints count on foot | FIXED (test_events_w137: "the banner has an instruction", "an expiry is told", "a win is told with its pay"; test_world_w137_b: "the rivals wait on the grid", "on foot in the start ring nothing starts", "in a car in the ring the countdown starts", "after 3 2 1 it is GO", "the race ends with its result on screen") |
| 6 | poor | The rift pays even if the hero never went near it | FIXED (test_events_w137: "a rift the hero never entered pays nothing", "floating inside the rift charts it and pays") |
| 7 | poor | City events spawn on top of missions and while the hero is up on a tower floor | FIXED (test_world_w137_b: "60 s with a contract running: no street event on top of it", "60 s on floor 3 of a walk-in building: no street event below") |
| 8 | poor | A walk-in building forgets everything when it closes | FIXED (test_towers_w137_b: "the men who were after him stand at its street door", "the dead man is still dead", "the floor gives no second pack") |
| 9 | poor | The fall-through guard covers only the foot tick; the last-resort rescue sends the hero to a city street | FIXED (test_world_w137_c: "70 m under the hills 1.5 km out: back on the ground where he is", "a body nobody drives stays on the ground there"). The flake of test_reach_w120: see TESTS |
| 10 | polish | Lightning flash and storm fog inside walk-in towers and shops | FIXED (test_world_w137_c: "a lightning strike does not flash the tower floor", "the room's air is clear, not the storm's haze") |
| 11 | polish | The teleport fails silently during the cooldown; an unused marker eats its cost | FIXED (test_world_w137: "a tap during the cooldown says so", "the unused marker runs out and its coherence comes back", "and the player is told") |
| 12 | polish | Rescue and drop complete from any height; events stand in the lanes; the hostage runs east through buildings | FIXED (test_events_w137: "20 m above it does not complete it", "it stands on the sidewalk, not in a lane", "60 rescues round the map all stand off the road"; test_world_w137_b: "20 m above him (a roof) frees nobody", "he runs 24 m along the sidewalk") |
| 13 | polish | The time of day is not saved | FIXED (test_world_w137_c: "loaded again it is 10:00", "read before the city exists, the hour waits for it") |
| 14 | polish | Shop doors became walk-in buildings with no shopkeeper | FIXED (test_towers_w137_b: "every walk-in building whose door was a shop has a shopkeeper's spot" 628 of 628, "the context button reads BUY", "a tap on BUY opens its trade window", in a SHOP AND FLATS and in a tower lobby) |
| 15 | polish | Only one building is open at a time; floors away from the hero have no furniture | NOT FIXED (why: both halves add draw calls and triangles wherever two walk-in lots are within 30 m of each other, which is every city block, and the budgets have no room: HIGH death 169 of 170 draws, MED 277 977 of 280 000 triangles (2 k of room), LOW death 111 of 115. A second open building is one more mesh with a glass surface (+2 draws) and several thousand triangles; furniture on the floors not next to the hero is about 1 to 2 k triangles a floor. No limit may be raised. A neighbour's inside is also behind its own opaque city facade, so its shell would show only its roof stair house. Nothing was changed for this finding.) |

## What changed (game code)

- `scripts/world/world_w137.gd` (new, class WorldW137): the switch, `objective_active()` (board, contract, campaign step, side mission, heist, stealth job, chase, roam run), `sheltered(p)` (USE room, tower floor, street shop).
- 1 / 4: `scripts/world/city_chunks.gd` keeps lot -> (block key, first box, box count) and `set_lot_solid(lot, solid, base_only)`; a block that streams in while its lot is open comes without that lot's boxes (`_open`, applied in `_assign`). `TowerFloors._set_city_boxes` uses it when the lot has no named core shape. With per-part boxes reachable, the setback classes (offset, stepped, tiered, landmark, podium) of the outer districts are walk-in buildings too (they were left out for "no per-part box to switch off"): 1238 walk-in buildings, 1237 claimed doors (58 % of the 2130 doors; 607 setback lots stay USE rooms because their upper parts stand over the stair house).
- 2 / 11: `scripts/quantum/quantum.gd` `drop_marker(line)` (the marker's coherence back, cooldown ended, aim cancelled, a line), called by `InteriorGameplay._apply_enter`, `_apply_exit` and `force_exit`; `teleport()` refuses a marker from the other side of a door (`beacon_indoors`); a tap during the cooldown says TELEPORT RECHARGING n S with the deny sound; a marker that runs out says MARKER LOST · COHERENCE BACK.
- 3: `scripts/fx/atmosphere.gd` `set_indoor(v)` / `rain_out`: inside a USE room the rain value is 0 whatever the Weather cycle sets, the weather outside is kept and put back at once on the way out (`InteriorGameplay._hide_street` / `_restore_outside`). The Sfx rain bed follows `rain_now`, so it is silent too.
- 10: `scripts/fx/weather.gd` `_sheltered()` (the lens under a roof): `strike()` and `_apply_env` give no flash there, the fog multiplier eases to the clear state's (`_roof_k`, a third of a second at the doorway).
- 5 / 6 / 7 / 12: `scripts/world/city_events.gd` + `city_event_actors.gd`: banners with what to do (HOW), result lines (WON +N CR / LOST / STREET RACE CALLED OFF / RIFT CLOSED), `resolve(id, success, neutral)` and `closed`; the rift pays after RIFT_NEED 6 s inside, a time-out without that is neutral; rescue / drop / rift count only within REACH_DY 2.5 m of the street in height; rescue and drop stand on the sidewalk on the hero's side, out of junctions (`sidewalk_spot`), the drop's guards along the sidewalk; the freed hostage runs along his street (`flee_point`); the race: rivals held on the grid with the `hold` meta (never recycled), a start ring 16 m behind them, GET READY · 3, 2, 1, GO! once the hero is in the ring IN A VEHICLE, then 75 s, rings count for a driver only, a race nobody joined is called off (neutral); `may_schedule` (no event while an objective runs or the hero is on a tower floor).
- 8: `scripts/interiors/tower_floors.gd` `memo` (lot -> looted floors, gone foe slots, this session; cleared on new game / next sector), `_track_foes`, `close(handoff)`: men who are aware of the hero when the building closes behind him are put at its street door as street enemies (hp kept) or stay where they stand outside, and are not in the building next time.
- 14: `TowerFloors` `tw["vendor"]`, `keeper_uv / keeper_pos / buy_pos`, `_shop_tick`, `shop_prompt` (handed to the context button through `ShopFronts.prompt()`): the shopkeeper is one of the street floor's ACTOR_MAX people (no extra body, no extra draw), BUY opens the existing VendorScreen with the door's own vendor type.
- 9: `scripts/player/player.gd` `_fall_guard(prev_y)` (the guard of `_reach_after_slide` as one helper) after the whole foot tick (swim, snake swing / zip / flight / free fall) and after the settle tick; `rescue_if_lost` outside the city puts the hero on the terrain (or the water surface) at his own x / z.
- 13: `scripts/world/day_night.gd` `current`, `pending_hour`, `hour_now()`, `restore_hour()`; `scripts/progress/progress.gd` saves `[weather] hour` and restores it; a wiped save goes back to 21:00.

## Existing tests brought up to the wave (no check weakened)

- tests/test_city_events_live.gd "race completes after the checkpoints": the hero now has to be in a car in the start ring and wait the countdown; added before it: "on foot in the start ring the race does not start", "the rings do not count on foot", "in a car in the start ring: the countdown, then the race runs". The old flow is kept for `W137W_OLD=1`.

## TESTS AND PERF

- The six new checks: PASS on the new code, FAIL with `W137W_OLD=1` (table at the top). Every run under `flock /tmp/w137_godot.lock`.
- Related tests run once after the last change, all PASS: test_city_events_live, test_city_events, test_buildings_w134, test_rooms_w122, test_quantum, test_quantum_teleport, test_weather_states, test_w130_critic, test_reach_w120, test_critic_w134, test_doors_w122c, test_floors_w121, test_big_city, test_interior_gameplay_vendors, test_atmosphere, test_progress, test_day_night, test_safehouses, test_player_robustness, test_interior_seal_w133, test_lobby_cam_w135, test_street_w124, test_critic_w121, test_shops_w122, test_save_robustness, test_stairwell_w136, test_critic_w134_b, test_director_round2_b.
- test_interior_gameplay: FAIL 1 of 124, "the street is repopulated after the exit": the flake already written down in docs/HANDOFF.md (fails 2 of 3 runs on an unmodified HEAD); not changed.
- test_reach_w120 passed in its one run; that is one run, not a proof that its flake (finding 9) is gone. The guard itself is proven for the settle tick and the rescue; the swim and snake branches go through the same helper and have no check of their own.
- The full suite was NOT run (shared machine). The perf gate was NOT run: the wave adds no node, mesh or draw in the staged perf scene (the shopkeeper is one of the existing ACTOR_MAX people), but that is reasoning, not a measurement.

## OPEN PROBLEMS

- 15 not fixed (budgets, see the table).
- The ability wheel's disc holds its action for a fixed pulse; on a very slow frame (under 8 fps) that pulse is longer than the 0.22 s hold limit and QUANTUM TELEPORT becomes "aim and go" instead of a tap (seen in a loaded headless run, not on a phone frame rate). Not changed here (controls area).
- Walking OUT of a tower the camera is still in the doorway for a step, so the storm's flash and haze come back about a metre later than the hero's own exit.

## CHECKER (second pass on the builder's commit 1ba6a2d6)

Read the whole diff against the 15 findings, ran the six new checks on the new code and with `W137W_OLD=1`. All six fail on the old code. On the new code three of the six FAILED in the first run; what was found and done:

- Finding 5, a real gap, FIXED (test_world_w137_b: "with the traffic at its cap the race still has its 3 rivals"): a street race got NO rival whenever the traffic stood at its cap (`VehicleManager.spawn_traffic` returns null then), which is the usual state of a busy street: 2 of 3 runs of the builder's check had "0 rival(s)", a race against nobody. `CityEventActors.build` now makes room for each rival (`VehicleManager._free_slot`, the farthest ordinary car, as for a patrol) and holds each rival the moment it spawns. The check fills the traffic to the cap first and wants all 3 rivals; it fails with `W137W_OLD=1` (0 rivals).
- test_world_w137_c "a strike flashes" was a timing flake (1 of 3 runs): the exposure was read one frame after `strike()`, and one long frame of the loaded machine is longer than the whole flash. The three flash reads now happen in the strike's own frame (`strike()` + `Weather._apply_env()`); same thresholds, still fails on the old code.
- test_towers_w137_b "FIRE held by the finger kills one of them" failed once in 4 runs (cause not reproduced; the old loop kept the first man of the list as its target even when a nearer one stood in the open). The loop now aims at the nearest man, turns with the right thumb while FIRE stays held, prints the state if nobody falls, and counts a kill only when a man of the floor is DEAD (it counted a man who walked off the floor too). 3 of 3 runs pass after the change; that is not a proof the flake is gone.

Runs after the last change (all under `flock /tmp/w137_godot.lock`): test_towers_w137_b, test_world_w137_b, test_world_w137_c 3 of 3 PASS each and FAIL with `W137W_OLD=1` (10 of 13, 9 of 12, 6 of 12); test_events_w137, test_towers_w137, test_world_w137 PASS once and FAIL with `W137W_OLD=1` (16 of 21, 6 of 14, 8 of 18). Related, once each, all PASS: test_city_events_live, test_city_events, test_weather_states, test_day_night, test_progress, test_quantum, test_quantum_teleport, test_buildings_w134, test_reach_w120, test_interior_gameplay_vendors, test_shops_w122, test_floors_w121, test_save_robustness, test_player_robustness.

Perf gate, measured (the builder had only reasoned): `PERF_CHECK=1 PERF_AIR=0 tools/perf_report.sh` (staged view and the 4-enemy death; the airfield views were NOT run). No limit was touched.
- MED: total 131 draws, 279 055 and 278 143 triangles in two runs (limit 280 000), death 146 / 147 (limit 150): OK. With `W137W_OLD=1`: 278 033. The wave costs triangles on MED: about 0.1 to 1.0 k, so the room is about 1 k now, not 2 k.
- HIGH: total 153 draws, 391 572 triangles, death 169 (limit 170): OK (one run).
- LOW: total 100, 101, 102 or 103 draws from run to run (limit 100), death 111 to 113 (limit 115). NOT caused by this wave: with `W137W_OLD=1` the same view gave 100 three times and 103 once (81 visible draws, 145 826 triangles), in a clean user folder each time. A census of every visible mesh, old against new in the same state, differs in ONE thing: the street-detail mesh has 450 more triangles (the door surrounds of the doors that are walk-in now), no draw more. So the builder's "no draw added" holds, "nothing added" does not (+450 triangles LOW, more on MED), and the LOW gate itself flips between OK and OVER on the wave 136 code already. That flip is open for whoever owns the perf gate; I did not find its cause.
- The numbers also move with what other runs leave in the shared user folder (saves of other tests): compare only runs made with their own `XDG_DATA_HOME`.

Left as the builder said, checked by reading only: finding 9's swim and snake branches have no check of their own; finding 13's "hour waits for the city" check proves the waiting value, not that `DayNight.setup` then applies it (read in code: it does); finding 4's 58 % is a census (walk-in building + a box that can be switched off), walked for real in 5 buildings (4 block, 1 setback). The full suite was not run.
