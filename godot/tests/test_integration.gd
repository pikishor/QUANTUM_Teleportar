extends "res://tests/integration_base.gd"
## Integration test (headless): the REAL composed game, scenes/main.tscn, exercised through input actions. The walk and the checks are in tests/integration_base.gd; the sweeps over the whole
## city (every 5th building crown, every 4th junction) are in tests/test_integration_sweeps_a.gd and _b.gd, so that no part needs the whole watchdog (wave 145 CI).
## Run: tools/test.sh tests/test_integration.gd

const TIMEOUT_SECONDS := 120.0                      ## the whole composed game incl. the 6 km terrain world takes about 60 s on a loaded machine
