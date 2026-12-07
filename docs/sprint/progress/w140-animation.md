# w140-animation

Animation / feel faults of `docs/sprint/score_w139.md` (area 2, 3/10, and the matching rows of Combat and Vehicles):
"thin impact: no stagger, no hit-stop", "snake hits have no hit-stop", "vehicles have no body motion or crash response",
"the tank still reads 0 km/h in every frame", "the MED bike again ends at 0 km/h with BACKING OUT against a car".

Built on the existing systems: `GameFeel` (the event table that drives `FX.shake`, `CameraRig.hit_stop` / `punch_fov`, haptics),
`AlienCreature` (the base of every roster foe and boss), the car body springs in `Vehicle._sync_body`, the wedge / BACKING OUT rule in `Vehicle.step_drive`.
Nothing was rewritten. One switch for the fail-first runs: `W140A_OLD=1` = the wave 139 feel and driving rules.
No limit was raised, no existing test was changed, no asset was touched.

Earlier attempt: the two worktrees of the cut-off run (`wf_1e58e665-9ed-1`, `-2`) hold w140-controls and w140-visuals work only; nothing for this area, so this started from origin/main.

## Status

| # | Fault (score_w139) | Status | Cause | Fix | Check (fails on old) |
|---|---|---|---|---|---|
| 1 | No hit reaction on foes that never stagger, bosses do not react to fire | FIXED | `stagger()` is a no-op on bosses and on the NO_STAGGER foes (strider, crawler, turret, plate brute, shield bearer); others only froze their pose | `AlienCreature._hit_kick`: every hit that lands kicks the root away from the shooter on a spring (snap, one small wobble, settles in about 0.4 s). Bigger for a crit or a big share of hp, 0.7x on a boss. Visual only: the hit shapes do not tilt and nothing is interrupted | `test_w140_feel` #1: strider peak 0.048 rad, titan 0.025 rad, both back to 0 in 1 s (old: 0.000) |
| 2 | No hit-stop on hits (only heavy kills and slams) | FIXED | `GameFeel` had no hit event | `heavy_hit` (crit or heavy weapon, not a kill): 0.035 s stop, light shake, 20 ms buzz, fired from `PlayerWeapon` after the damage. A gate (`STOP_GAP` 0.3 s) keeps a fast gun's hits from chaining stops into slow motion | #2 stop on, ends, a second hit within 0.3 s gets no stop |
| 3 | Snake hits have no hit-stop | FIXED | the snakes spec's hit-stop row was never built | `snake_hit` (0.06 s stop, shake 0.32, FOV kick 1.5, 45 ms buzz) when a `SnakeBlasts.burst` hits a foe or a vehicle | #3 sp_fire burst on a foe: stop on, shake 0.32 (old: no stop) |
| 4 | Camera does not react to the hero's crashes | FIXED | `Vehicle.crash()` only dented and hurt; no feel event | `crash` (shake 0.35) over 8 m/s, `heavy_crash` (shake 0.75, FOV 3, 0.05 s stop, 110 ms buzz) from 15.5 m/s, driven vehicle only. A side hit now also rocks the body over (roll rate) | #4 20 m/s: shake 0.75 + stop; 10 m/s: shake 0.35, no stop (old: 0.00) |
| 5 | Bike body: lean only, no suspension | FIXED | `_sync_bike` had a lean and a damped nose lift, no springs; the crash kick went into springs only cars read | the car spring code moved into `Vehicle.body_spring()` (cars call it unchanged); the bike (driven or within 70 m) uses it for fork dive under the brake, road seams and crash bounce | #5 brake from 18 m/s: pitch -0.063; crash: heave -0.078 (old: 0) |
| 6 | Tank hull: a damped pitch only | FIXED | `VehicleCraft.sync` tank branch | the tank hull uses `body_spring()`: squat / dive, a sway out of a turn, crash rock; the old pitch stays at 0.4x under it; the w129 gun recoil rock is still added on top | #6 crash: heave -0.067, pitch 0.021 (old: 0) |
| 7 | The tank does not move by touch (0 km/h in the frames) | FIXED for the cause found | The tank DOES drive by the stick (21 m in 3.5 s in the critic's ride). It then noses into a building (the right-steer part of the ride) and stays there at 0 km/h for good with the stick held: a tank is a craft, and the wedge / BACKING OUT rule only ran for cars, bikes and hover craft | the tank runs the same wedge rule (stick held, under 1.4 m/s, wall contact, 0.8 s): it backs out 0.9 s with the hull turned, then a short steer-away (a tracked hull pivots the same way both ways) | `test_w140_drive` #1, the critic's ride by real fingers for 10 s: 10 to 20 m in the last 3 s, 1-2 BACKING OUT (old: 0.0 m, 0 m/s) |
| 8 | MED bike ends at 0 km/h with BACKING OUT against a car | FIXED for the causes found | (a) wave 137 #16 made a car's hull never count for BACKING OUT (right for a car in a queue), so a bike pinned on a car's flank crawled or stood there; (b) the bike reverses fast, and a full-lock back-out swung it about 90 degrees, straight into the next wall | (a) a BIKE held still against a car's hull for 0.9 s now backs out too (cars still never do: `test_w137_vehicles_b` #16 passes); (b) the bike backs out with half lock, then a 0.5 s steer-away; a second back-out within 6 s reverses 1.5x as long | #2 real finger on GAS for 12 s into a parked van's flank: longest stand 1.75 s, gets 51 m away (old: 3.25 s crawling on the van, then a wall) |

Not done (out of reach this wave, called out by the score): mocap / blend trees / foot IK, an aim offset for the hero's shooting pose, haptics on a real phone.
The operative foes (`em:` humans) already had a rig flinch; the flying drones keep their slow-down only.

## Tests
- `godot/tests/test_w140_feel.gd`: #1-#6 above. New code PASS 21 of 21; `W140A_OLD=1` 12 of 21 fail (every feel check).
- `godot/tests/test_w140_drive.gd`: #1-#2 above, real `InputEventScreenTouch` fingers for the walk, ENTER, the stick and GAS. New code PASS (LOW and MED); `W140A_OLD=1` 2 fail (the tank and the bike checks).
- `godot/tests/dev_w140_anim_probe.gd`: the critic's ride for any kinds (`KINDS=tank,bike Q=0|1`), prints speed per 0.25 s; not a CI test.

## Runs
Every Godot run under `flock /tmp/w137_godot.lock`.
- Regressions PASS: test_game_feel, test_combat_feel, test_weapon_feel, test_vehicle_logic, test_vehicle_realism, test_w137_vehicles_a / b / c, test_w138_vehicles_a, test_w139_vehicles,
  test_enemies, test_stability, test_director_round3_a, test_director_round4_a, test_tanks, test_tankmoves_w129, test_snake_blasts_w119, test_snakes_w139_kit.
- `test_w140_drive` at MED (`Q=1`): PASS (tank 10 m in the last 3 s; bike longest stand 1.75 s).
- Perf `PERF_CHECK=1 tools/perf_report.sh 0 1 2`: LOW total draws 98 of 100, MED triangles 278153 of 280k, HIGH verdict OK: the same as the base (no mesh, material or node was added).

## Checker (wave 140)

Reviewed the diff of e449dcd7, ran both new tests and their old-code runs, the perf gate to its exit code, and 16 of the builder's 18 regression tests. One fault found and fixed, three test gaps closed (commit 868a1036).

### What was wrong
- **#7 tank, the fix was a coin toss.** With the stick straight the side of the back-out was `randf()`. In the critic's ride the tank met the building at an angle and half the time swung INTO it: in my probe it took 3 BACKING OUT and 13 s (wall at 3.75 s, free at 16.5 s). The builder's own check (#1, more than 3 m in the last 3 s of 10) passed by luck: 3.3 m at LOW, 3.5 m at MED in my first runs, and 2.5 m (FAIL) in a later run of the builder's rule. The "10 to 20 m" of the builder's report was the lucky toss.
  Fix (`Vehicle.step_drive`, `Vehicle._move`): the hull keeps the normal of the last wall it met (`_wall_n`); a tank with the stick straight backs out with its nose swung to the side that face looks to (the open side; the sign is flipped for a wheeled tank, whose nose swings against the lock in reverse). Head on (no side), a second try within 6 s keeps the side of the first. Cars, bikes and a held stick are unchanged. `W140A_COIN=1` restores the builder's toss for the fail-first run.
  Now: #1 gives 10.1 m in the last 3 s at LOW and MED; held for 16 s the tank is clear with 2 BACKING OUT (the building, then a second obstacle 12 m on) and 8.6 m/s at the end.
  Still true: in the critic's 10 s ride the tank stands or reverses for about 4 of the 10 s (two obstacles in its way). It is no longer stuck, but frames of that ride can still show a low speed.
- **Test gaps** (no code fault behind them):
  - `test_w140_feel` #2 fired `heavy_hit` by hand only; the line in `PlayerWeapon._hit_target` was not under test. New #7: a revolver body hit that does not kill stops the frame (last event heavy_hit), a carbine body hit does not.
  - #6 "the hull model moves" could not fail (`or hmin < -0.02` repeated the check before it). It now reads the model's own offset (0.040), and a side hit must roll the hull and the model (0.017 rad): the header promised a roll check that was not there.
  - `test_w140_drive`: new #3 (the side of the back-out, 4 times each way, set by hand on the seated tank) and #4 (the critic's ride by real fingers for 16 s: 2 BACKING OUT at most, over 12 m in the last 3 s, over 6 m/s at the end). No existing check was changed or loosened.

### Runs (all under `flock /tmp/w137_godot.lock`)
| Run | Result |
|---|---|
| test_w140_feel, new code | PASS, 25 of 25 |
| test_w140_feel, `W140A_OLD=1` | FAIL, 14 of 25 (every feel check of #1 to #7) |
| test_w140_drive LOW, new code | PASS, 11 of 11 (tank 10.1 m; bike longest stand 1.75 s, 56.6 m; side 8 of 8; clear 19.3 m, 8.6 m/s) |
| test_w140_drive MED (`Q=1`), new code | PASS, 11 of 11 (tank 10.1 m; bike 1.75 s, 51.1 m; side 8 of 8; clear 19.3 m) |
| test_w140_drive, `W140A_OLD=1` | FAIL, 4 of 11 (#1 0.0 m, #2 3.25 s, #3 no back-out, #4 0.0 m) |
| test_w140_drive, `W140A_COIN=1` (builder's tank rule) | FAIL, 3 of 11 (#1 2.5 m, #3 3 of 8, #4 3 BACKING OUT and reversing at the end) |
| builder's commit as handed over (before my fix), LOW / MED / old LOW / old MED | PASS (3.3 m) / PASS (3.5 m) / FAIL 2 of 7 / FAIL 2 of 7 |
| Regressions, none edited | PASS: test_game_feel, test_combat_feel, test_weapon_feel (these three ran before the tank change; they do not touch it), test_vehicle_logic, test_vehicle_realism, test_w137_vehicles_a / b / c, test_w138_vehicles_a, test_w139_vehicles, test_enemies, test_tanks, test_tankmoves_w129, test_snake_blasts_w119, test_snakes_w139_kit, test_stability |
| `PERF_CHECK=1 tools/perf_report.sh 0 1 2` (with the checker's change) | exit 0. LOW total draws 97 of 100, MED triangles 278153 of 280k, HIGH OK; all airfield views PASS on the three tiers |

Not run by the checker: test_director_round3_a, test_director_round4_a (the builder reports them passing), the full suite, and the critic's own probe (`dev_w135_critic.gd`) at 844x390.
Not checked: how the hit kick, the hit-stops and the body springs look on screen (no frames were taken; the tests read numbers only), and haptics on a phone.
`test_w140_drive.gd.uid` is still not generated (headless runs do not write it); the test runs without it.
