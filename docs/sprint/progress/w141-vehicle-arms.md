# w141-vehicle-arms progress
- Armed vehicles (HUD buttons, new loadouts): NOT DONE. Existing tank/air arms and touch buttons were found but not extended.
- ENTER front-of-camera: reach_query uses camera yaw and a forward-cone bonus (W141E_OLD=1 restores old). The test case passes on old code too, so the skip was NOT reproduced; unproven.
- Sport car fire under heat: Vehicle.ram_amount caps police rams at a 45 percent hull floor (W141R_OLD=1 old). Test fails on old, passes new. Gunfire not capped.
- Test: godot/tests/test_w141_vehicle_arms.gd. Perf and test_w140_enter NOT rerun.

## Checker
- Diff reviewed: ram_amount caps rams at a 45% hull floor; reach_query uses the camera yaw plus FRONT_BONUS in a forward cone.
- Run under flock: test_w141_vehicle_arms PASS (exit 0); with W141E_OLD=1 W141R_OLD=1 FAIL (exit 1, caused by #2 only); test_w140_enter PASS.
- The #1 ENTER check passes on the old code too, so it proves nothing. The ENTER change is unproven and uses a direct reach_query call, not touch events. Not fixed.
- Armed vehicles: not started. The design doc docs/design/quantum_amped.md does not exist in the repo.
- Perf check not run. The diff touches no rendering, only gameplay logic.
