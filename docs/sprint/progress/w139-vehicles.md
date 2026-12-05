# w139-vehicles

Vehicles under police heat (`docs/sprint/score_w138.md`, Vehicles): the 7th vehicle was pooled before the hero reached it, and ENTER on the 8th took a passing `vael_patrol` while the quad stood 17 m away.
Code: `godot/scripts/vehicles/vehicle_manager.gd` (switch `W139V_OLD=1` = the wave 138 rules). Test: `godot/tests/test_w139_vehicles.gd`.
No limit was raised, no existing test was changed.

| # | Fault | Status | Cause | Fix | Check (fails on old) |
|---|---|---|---|---|---|
| 1 | The vehicle the hero walks to is pooled under police heat | FIXED for the two causes found (see "Not shown") | The wave 138 keep fell on the NEAREST STANDING car. (a) A car shoved over 1.5 m/s (a police ram) was no longer "standing", so the next slot hunt or trim took it. (b) Any other standing car nearer to the hero (the starter, his last ride, a kerb car, a stood-down patrol) took the keep, and the car he walked to was the farthest unprotected one. | `_pick_target`: the kept car is the one he aims for (distance minus up to 12 m along his walk / view direction). It sticks (6 m bonus, followed out to 40 m, even when shoved), it is refreshed every physics tick, and cars that are protected anyway (starter, ride, held, outside the cap) never take the keep. | #1 shoved van, police slot hunt and trim; #2 a sedan beside the hero nearer than the van, cap over-filled as the critic's probe does |
| 2 | ENTER takes a passing police car instead of the vehicle he aims for | FIXED | `reach_query` scored a moving police car in reach like any car (1 m penalty); with the target still out of reach it was the only candidate. On the old code the press also sent the quad back to the pool (the patrol became his ride). | A moving police car with a driver (patrol, cop or siren kind, over 1.5 m/s) is not offered while the hero has a driverless car to aim for within 25 m (`aim_car`), and it gets +100 m so any other car in reach wins. With no other car in range it is still taken. | #3 chasing patrol in reach while he walks to a quad: the ENTER slot stays empty, then ENTER seats him in the quad; #4 guard: the patrol alone is taken by a finger on ENTER |

## Runs
Every run under `flock /tmp/w137_godot.lock`.

- New code: `test_w139_vehicles` PASS, 17 of 17 checks.
- Old code (`W139V_OLD=1`): 8 of 17 fail. #1: van gone after the slot hunt. #2: van trimmed, the sedan beside him kept. #3: label ENTER, the finger put him in `Car_vael_patrol`, the quad was gone. These are the critic's two symptoms.
- Regressions PASS: test_w138_vehicles_a, test_w137_vehicles_a / b / c, test_vehicles, test_vehicle_logic.
- test_controls_w118: 3 runs on the new code, 1 failed 1 of 185 checks ("a tap on HORN sounds the horn", the hero seated in a sedan); 2 runs on the old code passed. The targeting code does not run while he drives, so this looks like the known flake of that test, but 3 against 2 runs does not settle it.
- Perf gate, run in two parts because the one-command run (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`) hit the 10 minute tool limit after the three tier results and before the air views: tiers LOW total draws 98 of 100, MED triangles 278153 of 280k, HIGH OK (all `verdict=OK`, same numbers as the base); then `tools/air_perf.sh 0`, `1`, `2` each RESULT: PASS. The gate's own exit status was not seen.

## Not shown
- The critic's exact session (LOW run 1, helicopter flight, then van and quad) was not reproduced. The two causes were found by reading the keep rule; the tests build those states by hand (the shove is `car.speed = 6`, the patrol is held beside the hero at 5 m/s).
- Other ways a car can go are untouched: a target wrecked by ramming, `_reset_all` on a hero death, the 124 m streaming radius.
- A police car that has stopped (under 1.5 m/s) beside the hero is still offered by ENTER.
- Behaviour change: while the hero on foot has a driverless car within 25 m, a moving police car cannot be hijacked.
- The cap can overrun by one more car than before: the kept target is now always an unprotected car, also when the hero stands beside his own ride.

## Checker

Reviewed the diff of 472a3347, ran the new test on the new and the old code, re-ran the regressions and the perf gate. Every run under `flock /tmp/w137_godot.lock`.

**One fault found and fixed.** The builder's ENTER rule refused a moving police car whenever ANY driverless car stood within 25 m of the hero, also one behind him that he neither walks nor looks to (his starter at the kerb). The hijack of a passing police car was switched off in most of the city.
- Fix (`_aims_ahead` in `vehicle_manager.gd`): the police car is refused only when the car he aims for lies ahead of him, within 60 degrees of his walk / view direction.
- Test #5 `_patrol_car_behind` (real finger on ENTER): a sedan 15 m behind him, a chasing patrol beside him, ENTER takes the patrol. It failed on the builder's commit (label '', not seated) and passes now. It passes on the wave 138 code too, as it guards behaviour that wave 138 had.

**Fail-first confirmed.** `test_w139_vehicles`: new code 19 of 19 pass (2 runs). `W139V_OLD=1`: 8 of 19 fail, all [old fails] checks of #1, #2 and #3 (#3: label ENTER, seated in `Car_vael_patrol`, quad gone). #4 and #5 are guards and pass on both.

**Regressions (new code):** test_w138_vehicles_a, test_w137_vehicles_a, test_w137_vehicles_c, test_vehicles, test_vehicle_logic, test_traffic_police_feel PASS (1 run each); test_controls_w118 PASS 2 of 2 (the builder's HORN failure did not come back).

**Open: test_w137_vehicles_b is intermittent.** Check #17 "a helicopter 1 m up flying into a parked bus hits it" failed in 4 of 21 runs on the new code and in 0 of 10 runs with `W139V_OLD=1`. That difference could be chance (about 1 in 5), so it is not settled either way.
- What happens in a failing run: the helicopter hits the bus (hp 520 -> 284, bus 800 -> 728), then about 0.4 s later the bus goes back to the pool with the list at its cap (6 of 6), and the helicopter flies on through the empty spot.
- The hero is seated in the helicopter then. With him seated the wave 139 keep returns null exactly as the wave 138 one does, so by reading the code the two versions treat the bus the same. Which car hunt took the bus was not traced: the run that printed the car list did not fail again in 11 tries.
- Not known whether origin/main shows it; it was not run there.

**Perf:** `PERF_CHECK=1 tools/perf_report.sh 0 1 2` ran to the end with exit status 0 (in the background, about 35 minutes with the lock shared). LOW total draws 96 of 100, MED triangles 278153 of 280k, HIGH verdict OK; air views tier 0, 1 and 2 `RESULT: PASS`.

**Still true from the builder's "Not shown":** the critic's session was not reproduced; the shove and the patrol are placed by hand; `_free_slot` and `_trim_to_cap` are called by hand in #1 and #2. The +100 m score of a moving police car against another car in reach has no test.
