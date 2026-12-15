# w142 vehicle-fire progress

Task: prove every vehicle weapon button fires by real touch, arm the planes, prove QBOMB, make reef_lurker and kraken_arm damageable.

## Changes
- `scripts/aliens/alien_creature.gd`: `WET_SHOT` (reef_lurker, kraken_arm). `_hunted_under()` is true for these once the hero is inside their sight, not only after they hunt (a first shot never reached a body that had not woken). The enemy group follows it every tick. Burrowers (cls BURROW) are not in the set; the stalker blink guard (specialist.gd) is untouched.
- `scripts/vehicles/air_arms.gd`: roles light, light twin, trainer, aerobatic, racer, glider, bush, crop duster, seaplane now carry rockets / bombs / minigun / flares.
- `scripts/vehicles/vehicle_specs.gd`: WING GUNS for p_cub, p_trainer, p_biplane, p_duster, p_seaplane, p_bush, p_twin, p_racer, p_glider (so the FIRE button shows).

## Tests (fingers at 844x390)
- `tests/test_w142_vehicle_fire.gd`: tank FIRE / SHELL / COAX / SMOKE, apc FIRE / HMG, sport FIRE.
- `tests/test_w142_air_fire.gd`: heli FIRE / ROCKET / FLARE, p_cub FIRE / ROCKET / BOMB, h_quantum QBOMB.
- `tests/test_w142_water_shot.gd`: reef_lurker and kraken_arm hittable in sight, dune maw buried is not.
- Perf: no new nodes or effects; the planes reuse the pooled AirRockets and AirArms.

## Results
- New tests pass: test_w142_vehicle_fire, test_w142_air_fire, test_w142_water_shot. Against origin/main sources the air test fails (p_cub has no FIRE or arm button) and the water test fails 10 of 18 checks.
- Regression runs pass: w141b_impact, w141b_vehicle_arms, planes_w126 a-d, air_w126, blast_registry_w127, enemy_variety, alien_world, water_world.
- Perf report (tools/perf_report.sh) NOT run: the shared lock was held by other agents' perf runs. The change adds no draws, nodes or effects (arms objects only, pooled rockets).

## Checker
- Diff reviewed: no problems found in alien_creature.gd, air_arms.gd, vehicle_specs.gd.
- Re-ran under flock: test_w142_vehicle_fire, test_w142_air_fire, test_w142_water_shot all pass.
- Old sources (scripts/ at origin/main): air_fire FAILS (3 fail lines), water_shot FAILS (11 fail lines); vehicle_fire passes on old code (it covers weapons that already existed, so it guards against regressions only).
- Perf gate (PERF_CHECK=1 tools/perf_report.sh 0 1 2) was started under flock but was killed by the 30 min background limit with no output: NOT verified. Needs a run with a longer limit before merge.
