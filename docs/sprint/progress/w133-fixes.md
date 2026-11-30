# w133-fixes progress log
GOAL: owner round 8 items 3 (reload), 5 (cars inside interior room), 6 (railway track consistency). Tests test_reload_w133(_b).gd, test_interior_seal_w133.gd, rail checks.
STATUS: ALL DONE. Related tests PASS; perf city LOW/MED/HIGH OK; airfield LOW heli 118 OVER (pre-existing per w133-identity), MED/HIGH air did not finish under load. HANDOFF section written. Report sent.
DONE:
- godot/tests/dev_w133_reload.gd: logic probe of all 229 weapons (tick level): numbers sound; gaps found by touch test.
- godot/scripts/player/player_weapon.gd (w133-fixes, switch W133R_OLD=1): (1) an empty magazine reloads by itself with the finger off FIRE
  (charge guns / bows fire on release and NEVER auto-reloaded; also any tap that ended before a tick saw ammo 0; also a gun taken back after WEAPON mid-reload, and after a car);
  (2) start_reload clears _burst_left (a burst left over fired 2-3 rounds of the new magazine with no finger: burst 33/36);
  (3) INFINITE AMMO (demo): RELOAD runs the reload (pose/sound) on the pinned-full magazine (was a dead button for every gun). start_reload(show := false).
- godot/tests/test_reload_w133.gd (part 1a: first half of the roster, normal play, real fingers, 844x390, LOW, time_scale 6, on the TEST GROUNDS range, ~85 s loaded),
  _b.gd (1b: second half), _c.gd (2: sprint / FIRE held / WEAPON mid-reload / car mid-reload / save+CONTINUE; 3: every weapon in DEMO). _b/_c preload the main file and set part_override.
- (b) godot/tests/dev_w133_seal_static.gd: all 947 walk-in towers + room strip vs roads, lanes, rail, kerb bays, site driveways: 0 overlaps. dev_w133_seal.gd room/tower sampling: no car inside (rain streaks inside a room for a while; drones fly through towers).
- (c) audit: track builders = RailKit (main lines; sleepers in rail_kit.gdshader kind 8 pitch 0.66, rails boxes 0.1 x RAIL_TOP 0.17), BridgeKit._rail (water viaduct trestles: OWN ballast, round strut rails r0.14 at 0.16, brown wood sleepers 0.85 pitch -> drawn ON TOP of RailKit's track = double track), OutskirtsKit._mine (gauge 1.5, wood sleepers 2 m pitch). Spots: tests/dev_w133_railspots.gd (mountain NORTH VIADUCT u 1191-1242, coast level crossing u 511, stations).
- godot/tests/dev_w133_chip.gd: probe of RELOAD chip taps (press reaches the game 1-2 frames late under load: test waits with until()).
- godot/tests/dev_w133_seal.gd: probe (SEAL_MODE=tower|room) of anything car-like inside an interior box.
- (b) ROOT CAUSES + FIX (switch W133S_OLD=1 = Vehicle.SEAL_ON false): (1) a walk-in SHOP's 1.8 m door let a sedan drive 4.7 m into the shop (dev_w133_ram.gd): vehicles-only DOOR BAR
  (Vehicle.DOOR_BLOCK layer 1<<11 in Vehicle.collision_mask; StaticBody bars in ShopFronts._build_colliders and TowerFloors._build_shell). (2) USE-door room (ORIGIN strip lies on the city's
  east boundary road x=1040): TouchControls' ENTER poll (VehicleManager.reach_car) promoted a near/parked street car within reach of the hero INTO the room (sedan at 1046,6). Fix: reach_car
  returns null in a room; AmbientCity._process pauses the street while InteriorGameplay.active; Vehicle.update_lod shows no street car in a room (tier change).
- tests/test_interior_seal_w133.gd: new PASS x3; W133S_OLD=1 FAIL (part 1 shop ram; part 3 alone FAIL deterministic with a parked car set at the door).
- (c) FIX (W133RAIL_OLD=1): BridgeWorld draws no trestle structure for rail bridges (RailKit's viaduct is the one track); RailKit.SLEEPER_* consts; shader sleeper colour darker (0.27,0.25,0.23);
  OutskirtsKit._mine uses RailNet.GAUGE + RailKit rail/sleeper dims/colour. Renders: scratchpad rail_before/ (t_001 trestle), rail_after/ (a_*), rail_before/m_* (mine old).
- (c) tests/test_rail_w133.gd: new PASS, W133RAIL_OLD=1 FAIL 3 (water viaduct second track, mine gauge, mine sleepers). Renders looked at: rail_before/t_001 (trestle wood sleepers over the line), rail_after/a_001 (= dry viaduct a_002), rail_after/mine_002 (mine spur now RailKit gauge/sleepers).
NEXT:
0. related tests -> perf (PERF_CHECK=1 tools/perf_report.sh 0 1 2, once) -> HANDOFF section -> report.
1. confirm old FAIL / new PASS of both reload files (scratchpad reload_runs.txt).
2. (b) run seal probe tower + room, find the leak, fix, test_interior_seal_w133.gd.
3. (c) rail audit + unify, before/after renders, checks.
4. perf at end (max twice), HANDOFF section, report.
DECISIONS:
- PlayerWeapon.RELOAD_W133_OLD (env W133R_OLD). Test uses TestMode.god (health only) and the view up the sky (own rockets killed the hero).
TESTS AND PERF:
- new: test_reload_w133_b PASS twice (part 2), part 3 pass in combined run.
OPEN PROBLEMS:
- rare (1/240) RELOAD fast tap whose press is never seen (dev_w133_chip, ts 4): not reproduced at ts 1.
