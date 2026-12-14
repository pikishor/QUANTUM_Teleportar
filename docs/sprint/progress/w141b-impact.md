# w141b-impact
1. CameraRig._tick_feel: real time is now wall-clock (Time ticks), not delta / time_scale; a 0.1 s stop lasts about 0.1 s real.
2. GameFeel.fire(event, target): one hit-stop per target per 1.5 s (TARGET_GAP) on top of the global 0.3 s gap; the gun passes the target.
3. Drone gets the hit-kick spring (kick / _tick_kick, also in Operative._place), so all em:* foes recoil (0.048 rad in test).
4. AlienCreature: a hunting burrowed/submerged foe is hittable, in the enemy group, takes 0.6x; a blinking stalker takes 0.35x instead of 0.
5. CameraRig._chase_vehicle_clear: a ray from the followed vehicle to the lens against other vehicles pulls the lens in front of them. In-glass (building) blocks not separately addressed.
Tests: tests/test_w141b_impact.gd (new); test_w140_feel #2 now waits real time. test_game_feel passes; test_w140_feel run hit the 150 s timeout under the shared lock, not confirmed. Perf not re-measured.

## Checker
- test_w141b_impact: 9/9 ok under flock, exit 0 (takes ~145 s of the 150 s harness timeout; tight on a loaded machine).
- Old code (scripts/ from origin/main): the test fails (compile error, GameFeel.fire has no target arg); per-check old-code failure only known for #2/#3 from builder runs.
- test_w140_feel and test_game_feel pass to the end.
- kraken_arm damage and the 28-sample chase blocked-rate remain untested.
