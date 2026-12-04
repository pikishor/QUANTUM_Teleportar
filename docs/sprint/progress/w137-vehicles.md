# w137-vehicles

Every finding of docs/sprint/audit_w137/vehicles.md, fixed in game code behind one switch: `VehicleManager.W137` (`W137V_OLD=1` = the wave 136 code, the fail-first runs).
Tests: tests/test_w137_vehicles_a.gd (touch / USE, real fingers), tests/test_w137_vehicles_b.gd (manager, police, own vehicles), tests/test_w137_vehicles_c.gd (street and highway traffic).
No limit was raised: the hero's ride stays inside the car cap (it is only protected from streaming, slot hunts and trims while he is within 600 m).

| # | Status | Fix | Test |
|---|--------|-----|------|
| 1 | FIXED | `VehicleManager.ride` + `is_ride()`: the last ride and the garage car are skipped by _stream, _free_slot, _trim_to_cap, _release_farthest, _separate_lane_cars. `reach_query()` is read-only; a street car is promoted only on the ENTER press. | test_w137_ride_kept (b) |
| 2 | FIXED | CALL CAR / HOVER-BIKE test the height over the local ground (`_above_ground`), place at the hero's ground height (`_summon_y`). | test_w137_call_open_world (b) |
| 3 | FIXED | While driving the stick never maps to sprint; a NITRO button (car, boat, bike) with a tank ring. | test_w137_touch_no_nitro (a) |
| 4 | FIXED | `UseRouter` (new): one target per press (nearest by hull edge / door distance, facing bonus, finger lock); the door no longer takes a press beside a kerb car; door button says GO IN. | test_w137_car_vs_door (a) |
| 5 | FIXED | reach score: own ride / starter / garage / called car -3 m, moving cars penalised, faced car bonus. | test_w137_enter_own_car (a) |
| 6 | FIXED | ram = hull contact (OBB) within 2.5 m of height, never an aircraft aloft; chase routes on the street grid unless within 25 m in line of sight. | test_w137_ram_height (b, ram + routing) |
| 7 | FIXED | chasing police/patrol cars within 60 m with a clear line, and the police helicopter's sighting, count as watchers. | test_w137_chase_seen (b) |
| 8 | FIXED | disguise only for a vehicle other than the last one he sat in or was seen in, unseen, 25 s cooldown. | test_w137_disguise_same_car (b) |
| 9 | FIXED | hunter spots on RoadLanes outside the city; spike strips on the car's own lane at road height (and they ignore cars 1.5 m above/below). | test_w137_cop_highway (b) |
| 10 | FIXED | `AircraftFlight.ground_y_at` uses the water surface; touching water = ditching (sinks, engine off, hero out swimming). | test_w137_heli_ditch (b) |
| 11 | FIXED | one decision for label and action (UseRouter / reach_query); 2 m above a car: no ENTER, HUD says GET DOWN TO ENTER. | test_w137_enter_label_matches (a) |
| 12 | FIXED | every USE reader (cars, doors, rail, ships, shops, lifts, RideUse labels) asks `UseRouter.owns()`. | test_w137_one_use (a) |
| 13 | FIXED | street / highway cars taken out by the overlap net or the jam breaker where the camera sees them dissolve over 0.6 s (no hull) instead of vanishing; a drifted car also looks down its own lane so it never slides back into a queue. | test_w137_vehicle_overlap (c) + test_vehicle_overlap |
| 14 | FIXED | near and highway cars behind a standing hull (F_STATIC) hoot, then drive round it when the corridor is free, then merge back. | test_w137_pass_parked (c) |
| 15 | FIXED | closed crossings publish BARRIER hulls in TrafficField (lane traffic stops); the train tests hull against hull, and hits highway road cars too. | test_w137_crossing (c) |
| 16 | FIXED | the auto BACKING OUT needs a recent static-world contact, never a car hull. | test_w137_no_nudge_queue (b) |
| 17 | FIXED (ground vehicles) | aircraft collide with cars, buses, trucks, tanks when the hull heights meet (`hulls_meet_y`). NOT with another aircraft while aloft: a plane's box is its wing span by its tail height, mostly air (see the checker's notes). | test_w137_heli_hits_bus (b) |
| 18 | FIXED | the struck highway car really moves: along its lane (s) and sideways (`_lat`, slide + steer back). | test_w137_hw_crash_moves (c) |
| 19 | FIXED | BAIL OUT 30 m or more over the ground (button word, EXIT; lower the door still says LAND FIRST, the wave 118 rule), auto bail under 15 % hp, an exploding vehicle throws the driver clear and spares him the blast. | test_w137_bailout (a) |
| 20 | FIXED (mechanism only) | no surface of the shipped city is registered yet (the stunt ramps still lift the car by their own fake flight); drivable raised city surfaces (group `drivable` + `Vehicle.register_drivable`) are followed; exits land on them. | test_w137_city_ramp (b) |
| 21 | FIXED | shallows drag progressively, scrape + TOO SHALLOW, the hull stops on the sand without a jump, exit onto dry land. | test_w137_boat_beach (b) |

New strings (NITRO, GO IN, GET DOWN TO ENTER, BAIL OUT, BAILED OUT ..., DITCHED, TOO SHALLOW) are in strings_es_veh.gd / strings_hi_veh.gd.

## Checker (wave 137)

Every new check was run under `flock /tmp/w137_godot.lock` on the new code (PASS: a 32 checks, b 39, c 17) and with `W137V_OLD=1` (FAIL: a 9 of 27, b 18 of 39, c 6 of 17: every `[old fails]` check fails, nothing else). No existing test file was changed by the builder or the checker.

The builder's tree broke five EXISTING tests. All five are fixed in game code, the tests are untouched:

| Existing test | What broke | Fix |
|---|---|---|
| test_vehicles (8 checks) | a door's ENTER prompt with no InteriorGameplay door behind it: UseRouter gave the press to the car; and the router's per-frame answer was stale when the prompt changed inside a frame | `UseRouter`: such a prompt keeps the press (the wave 111 rule); the stamp includes the prompt |
| test_factions_wanted (3) | the test's hand-set vehicle id followed by "on foot" no longer started a disguise | `Wanted._track_vehicle`: an id the tracker never saw him get into still counts; an exit of a car he was tracked in never does (#8 holds: test_w137_disguise_same_car) |
| test_helis_w125 (1) | #17: the ATLAS heavy lifter hung 11 m up in the box of the airliner parked beside the HELI LINE (8 m flown in 10 s) | `_collide_all`: an aircraft aloft does not collide with another aircraft (as in wave 136); it hits every ground vehicle (#17 test still passes) |
| test_controls_w118 (1), test_critic_w118 (2) | #19: the door said BAIL OUT at 6 to 19 m and a tap dropped the hero; wave 118 demands LAND FIRST and no drop there | `VehicleCraft.can_bail`: only airborne and 30 m or more up (BAIL_GLIDE_AGL), never for a plane rolling fast on the ground; the auto bail needs 4 m |
| test_touch (2) | the USE slot asked UseRouter even with a stand-in vehicle manager (no car ever in reach) | `TouchControls._router_on()`: the router only with the game's own VehicleManager |

One defect of the #1 fix found and fixed: with every slot of the car cap held by protected vehicles (LOW+ has 2 slots: the starter and his parked ride fill them) ENTER at a street car did nothing under a button that said ENTER, because no slot could be freed. `VehicleManager._ride_gives_way()`: on that press his farthest parked vehicle gives its slot to the car he takes (which becomes his ride). Police spawns and streaming still never take the ride. Check: test_w137_full_cap_enter (a, real finger). It passes on wave 136 and fails on the builder's first #1 fix (0 slots freed), so it is a guard, not a fail-on-old check.

Honest limits:
- #13: the overlap is not prevented at its source in every case; a car taken out in view now dissolves, and a drifted car looks down its own lane. test_vehicle_overlap passed first try in 2 of 2 checker runs; that is not proof that the CI flake is gone.
- #17: aircraft against aircraft in the air still pass through each other.
- #20: the mechanism only (see the table). The w136left branch makes the stunt ramps solid: the integrator must decide whether they register with `Vehicle.register_drivable`.
- #1 on LOW+ (cap 2): with the starter and the parked ride holding both slots no police CAR can spawn while he is on foot (on wave 136 the same held while he drove).
- test_world_missions_air failed once in four checker runs on the new code ("air race counts as a mission": 0 -> 2, with extra credits) and passed three times; it passed once with `W137V_OLD=1`. The credits of that test differ from run to run on both codes (free-roam discoveries along the flight), so this looks like a flake that was there before, but that is not proven.

Related existing tests run by the checker on the final tree (all PASS): test_vehicle_overlap (x2), test_vehicles, test_vehicles_city, test_vehicle_logic, test_vehicle_realism, test_traffic_ai, test_traffic_police_feel, test_traffic_density, test_cars_v2_traffic, test_factions_wanted, test_garage, test_hunters_w130 (+b, c, d), test_reach_w120, test_interior_gameplay (second run; one unrelated check failed in the first), test_interior_reach, test_interior_seal_w133, test_rail_w133, test_railways_ships, test_bridges_harbour_boats, test_helis_w125 (+b), test_helipads_w125, test_lifts_w121, test_airport_aircraft, test_air_w126 (+b), test_planes_w126 (+b, c, d), test_air_city_w135, test_air_clear_w134, test_airfield_w129, test_tanks, test_touch, test_touch_audit, test_touch_buttons_r7, test_controls_w118, test_critic_w116, test_critic_w118, test_flight_view_w116, test_doors_w122c, test_shops_w122, test_hud_gameplay, test_perf_budget. The full suite was not run (shared machine).
