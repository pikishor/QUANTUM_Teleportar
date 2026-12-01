# Wave 135 independent review (w135-critic)

The bot used only fingers in the real main scene, as a phone would (Game.force_touch, CrateReveal._quiet = 0, InputEventScreenTouch/Drag through Input.parse_input_event: the stick, view swipes, FIRE, ENTER/EXIT, GAS, UP, FLY).
Probe: `godot/tests/dev_w135_critic.gd` (phases foes, idle, look, veh, exit, heli, traffic, air, twin, stairs, marks). Rendered at 1200x540 (the phone's aspect) on LOW and MED; fight numbers for every enemy id headless.
Frames: `docs/sprint/review_w135/critic_*.jpg`. Switch `W135CR_OLD=1` turns off every fix of this review.

## Fixed (each with a finger check that fails on the old code)
1. **EXIT through a wall.** A bike, scooter or quad stopped by finger against the glass street LIFT cabin at the start corner; EXIT stepped the hero 1.5-3 m sideways straight THROUGH the cabin wall (frames critic_LOW_veh_cars_bikes.jpg, rows bike/scooter/quad "out": the LIFT floor panel opens). `VehicleManager._exit_point` asked only `is_inside_building` (which knows no lift cabin, kiosk or open walk-in tower) and used the first side even when all four were refused.
   Fix: `_exit_clear` (a ray from the seat to the spot and a body-sized capsule must be free of world colliders), six more spots, else onto the car's roof. Check `tests/test_critic_w135.gd`: new PASS 60/60, old FAIL 3.
2. **Blast marks hanging in the air.** After a street fight 2-4 m black "broken windows" with a white jagged rim, cracks and soot hung beside the hero (critic_MED_look_marks_before.jpg: the black shapes at the left of every frame; critic_LOW_look_rows.jpg). A dump of the live marks: 6 of 6 wall marks off their wall. The blast's wall rays hit a pooled street-prop collider (a lamp pole, a kiosk) or the edge of a facade and the whole quad went there (BlastMarks.blast wall loop and StructureDamage windows / chips / breaches, wave 113 code).
   Fix: `BlastMarks.wall_fits` (all four corners must touch a wall; the part under the street is allowed). Check `tests/test_critic_w135_b.gd` (16 rockets fired by finger round the corner): new PASS (7 wall marks, 0 hanging), old FAIL (10 of 17 hanging). test_blasts_liquid_damage, damage_everywhere, blast_arsenal, blastfx_w128, critic_look_w113, vfx PASS.
3. **Helicopter off screen on take-off.** A helicopter parked beside the corner tower and lifted with UP by finger was never on screen from 0 to 50 m (critic_LOW_veh_craft.jpg row heli: a tower wall and a rotor arc at the bottom edge). The tower cut the chase arm to 27 % while the lens stayed 6 m above the rotor looking level.
   Fix: `CameraRig._short_arm_tilt` (driving only: the lens tips down by the angle the shorter arm adds). Check `tests/test_critic_w135_c.gd`: new PASS (0 of 10 samples off screen), old FAIL (10 of 10 off). The open-street control is unchanged.

## What was played (LOW and MED, 1200x540)
- **Fights**: every EnemyManager type (24), every roster species (25), every foe / alien species (30) and the mercenary / authority troopers, each spawned awake 16 m ahead, the hero aiming by swipes and holding FIRE (carbine) up to 12 s. All small and medium foes drop in 0.2-7 s; with the hero not firing, each awake foe comes at him and hits him within 1.25-9.5 s. Still alive after 12 s, by design: the six verb bosses (armoured x0.1 until their verb; BULWARK's shield stops every shot), the titans, storm drake, hive warden, deep kraken. Water and burrow foes (sea leviathan, reef lurker, kraken arm, dune maw, sand leviathan) sit under the street when spawned on one: context, not a bug. No foe stuck in the ground or floating.
- **Vehicles** (12 kinds: sedan, sport, van, bike, quad, scooter, skiff, rover, tank, APC, helicopter, light plane): walk by stick, ENTER, GAS / stick / UP, EXIT. All seat and move; tanks drive by the stick (no GAS on screen, as designed); the plane shows "STICK UP FOR THROTTLE". The model kept its look when entered and driven (the only meshes that change are the far merge of the craft, hidden when the craft is owned, and the rotor discs).
- **Traffic and parked cars** from 4 / 12 / 25 / 45 / 70 m and from 30 / 80 m up: no shape change seen at the hand-over; street cars at 15-42 m still the one sedan shell (builder's open item).
- **Air** 150 and 400 m over the city at 8, 12.5 and 17.5 h (critic_LOW_air_3hours.jpg, critic_MED_air_traffic.jpg): no milky city any more. One of the three hours was dull and dark in each run (LOW 17.5 h, MED 8 and 12.5 h): the weather had moved on from the CLEAR the probe set at the start, so these frames are not a like-for-like sun test.
- **Twin bore** (finger on FIRE, live trooper, not frozen): 5 m one blast, 10 m two blasts 1.1 s, 15 m 3 blasts. Sawn-off 10 m 2.35 s; at 15 m it does not drop him (beyond its 9 m falloff, fine).
- **Stair door**: through the glowing door of two hotels and up to floor 1 by stick: reached.

## Grades: what is still weak (A good, B fair, C poor)
| Area | Grade | Why |
|---|---|---|
| Rebuilt roster bodies (hiveling, strider, crawler, plate brute, jet elite, beam sniper, wasp, turret) | B+ | Real models with joints and lights; read well at 6-15 m. |
| Shield bearer's shield | C | A flat card with a printed hex pattern, the most "lego" piece left on screen. |
| Mountain titan / mech colossus | B- | Smooth blobs and plain grey tubes for legs. |
| EnemyManager cartoon monsters (brute, stalker, walker, pouncer, mender, phasewright) | C | Bright toy style beside the realistic city; not rebuilt (builder's open item). |
| Five bosses on one model | C | Same body, different colour. |
| Near street cars / driven cars | A- / B | Same shape near and driven; no pop seen. |
| Street cars 15-42 m | B- | One stretched sedan shell. |
| Armour, aircraft | B | Bevels and camo help; the silhouettes are the old procedural ones. |
| Skiff, rover | C | Old chunky art. |
| Quad | B- | Still box-like at 3 m. |
| City from the air | A- | Clear at 8 and 12.5 h. |
| Stairwell views | C | Flat untextured grey walls; after a look swipe on floor 1 the screen is grey wall with the hero faded out (critic_LOW_stairs.jpg). |
| Blast marks | B | No longer in the air; the breach / broken-window art (black blob, white rim) is crude up close. |

## Found, not fixed
- Stairwell: grey wall frames after a swipe on floor 1 (the w135 lobby fix covers the lobby only); the stair walls have no texture.
- Switch name clash: `W135V_OLD=1` turns off BOTH w135-vehicles (near cars, kerb promotion) and w135-polish (vegetation refill). Each old-code check still fails, but the two cannot be switched apart.
- The "WANTED LOST" banner and the ZIP chip sit on the crosshair over the foe in most fight frames (the ZIP chip is the wave 117 zip target).
- Perf scene has no roster foe (builder's open item).

- MED frames before / after the fixes: critic_MED_look_marks_before.jpg (black shapes hanging at the left), critic_MED_after_fixes.jpg (street clean, EXIT beside the lift cabin, helicopter on screen climbing beside the tower).

## Perf
PERF_CHECK=1 tools/perf_report.sh 0 1 2, run once at the end: LOW draws 71 / total 92, 140k prims, death 110, OK. MED 93 / 124, 274k, death 141, OK. HIGH 106 / 141, 380k, death 157, OK. AIR LOW, MED, HIGH: PASS. No limit raised, no test weakened.
