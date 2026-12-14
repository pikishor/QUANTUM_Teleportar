# w141b-vehicle-arms progress
- New arms, all on the existing ARMS chip + AIM button (no new HUD layout, pooled AirRockets projectiles, BlastTable blasts so the wave 141 1.5x radius and spreading fire apply):
  - AirArms: MINIGUN (hitscan), QUANTUM missile (`ord_air_qmissile`, lock-on homing), QBOMB (`ord_air_qbomb`, belly drop). Added to gunship, attack/coax/naval/quantum/void/tilt helis, heli, plane, jet, fighter/ground attack/stealth/bomber/sci-fi roles.
  - TankArms: MINI (tank minigun), QATGM (quantum guided missile, AP zone hit), salvo for tank and apc; artillery and aatank gain mini + qatgm.
  - Labels MINIGUN / QUANTUM / QBOMB added to touch DYNAMIC_LABELS with es / hi strings.
- Test: godot/tests/test_w141b_vehicle_arms.gd (real fingers: ENTER, ARMS, AIM on gunship and tank).
- ENTER front-of-camera and sport-car heat fire: already in w141 (W141E / W141R); no new repro of the failure was found, so no new code. Status NOT proven (see w141-vehicle-arms.md checker notes).

## Checker
- New test run to the end under flock: RESULT PASS (22 checks).
- Old-code proof: with air_arms.gd and tank_arms.gd reverted to origin/main the test FAILS (loadout, ARMS chip, AIM fire, BlastTable checks all fail; the tank part then times out). There is no W141B_OLD switch; the test header now says so.
- Not fixed / unproven (unchanged): ENTER-front-of-camera, sport car stall/fire under heat 2.5. QBOMB firing is not in the touch test. PERF_CHECK not run (no new draws/meshes claimed).
