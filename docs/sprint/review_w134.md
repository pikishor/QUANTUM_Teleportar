# Wave 134 independent review (w134-critic)

The bot used only fingers in the real main scene, as a phone would (Game.force_touch, CrateReveal._quiet = 0, InputEventScreenTouch/Drag through Input.parse_input_event).
Probe: `godot/tests/dev_w134_critic.gd` (phases bld, lurk, lunge, lobby, forest, air, haze, guns). Rendered at 1200x540 (phone aspect); frames are in `docs/sprint/review_w134/critic_*.jpg`.
Switch `W134C_OLD=1` turns off every fix in this review (TowerFloors.critic134).

## Buildings (LOW, rendered; frames critic_sheet_b1/b2/b34, critic_sheet_lobby)
- Five different buildings: offset hotel, office, apartment, hotel and warehouse. The bot went in through each glowing door, climbed EVERY floor by the stairs with the stick and stepped onto each roof. All reached.
- The fight on floor 2 worked. Five cars driven at the doors by finger each stopped 1.05 m before the door line: no car got in.
- **FOUND + FIXED A**: armed men walked INTO the stairwell/lift block. Drone._step tested only the leading diagonal point, so a man slipped past a box corner and stood inside the lift's side wall, where he could not be shot and his bolts died at once. This happened in 3 of 4 buildings while the hero waited on the stairs.
  Fix: `TowerFloors.walker_blocks(p, r)` (whole body radius, lift block to end + 0.2) used in `Drone._step`.
- **FOUND + FIXED B**: in narrow buildings (inner width < 11.6 m) the w122 top-floor group spawned in the lift bay. Fix: clamp v.
- **FOUND + FIXED C**: melee measured flat distance only. On floor 2 a katana killed men on floors 1 and 3, and the EMBERFANG lunge dashed 4 m at a man on the floor below and killed him through the slab.
  Fix: `PlayerWeapon.melee_reach_clear` (line of sight from chest to centre/head) in `_melee_swing`; `EnergyW134.tap_lunge` needs line of sight and |dy| <= 1.8.
- Checks: `tests/test_critic_w134.gd` (men in the block, top group): new PASS 7/7, OLD FAIL 3. `tests/test_critic_w134_b.gd` (blade through floors and walls): new PASS, OLD FAIL 3.
- Not fixed: when the hero walks to the stair door in the lobby of 3 of the 5 buildings, the camera pulls in to 1.0 m. The hero fades out by design (TOWER fade) and a grey wall fills the phone screen for a moment (critic_LOW_b4_warehouse_lobby.jpg). On upper floors the stair block's flat untextured walls fill half the view in some looks.

## Forest pop (headless LOW, 40 s per mode, tests/veg_pop_lib.gd)
- On foot: 0 pops over 381 m. Flying low: 0 pops over 1417 m.
- **Driving: 11 pops over 954 m** (8 g_grass1, 1 g_bush2, 1 g_grass2, 1 g_poppy). An earlier run had 19. The pops come in bursts on turns at 25 m/s while the refill lag is 0.2-0.45 s (worst 1.2 s): the refill covers a capsule along the old heading, and on a turn the new heading falls outside its 5 m SLACK.
  The builder's 12 s paths have no such turns. NOT fixed: widening the capsule costs triangles under a budget that is already close.
- At render speed (a few fps on this machine) the same drive gave 1129 pops and the flight 13. Treat this as a stress result, not a phone number.

## Air haze (frames critic_sheet_air_low, critic_sheet_air_med, critic_sheet_haze)
- MED: the city at 150 and 400 m is crisp and the forest reads.
- LOW: one run gave a milky city from 150/400 m, with rooftops showing only as neon outlines (critic_LOW_air_city_400.jpg). A second run at another time of day was readable.
  Fog density was the same in both runs (0.0005 at 400 m, 0.00112 at 150 m, weather clear, no mountain boost). With fog off the city is sharp, and height fog plays no part.
  My suspicion is that sun scatter on the haze makes LOW milky at some sun angles. NOT fixed; still open.

## Weapons (FIRE held by finger, operative 10 m ahead, LOW)
- Plasma (w_solar) 6 shots / 0.55 s with HEAT shown. Charge pistol (w_hex) one charged shot 0.9 s. Blade (w_fang) lunge drops him at 6 m. Beam (w_zenith) 1 shot / 1.05 s.
- Most of the 20 old guns drop him in 0.4-1.0 s. The slow ones:
  - g_twinbore: 5 blasts / 5.2 s (mag 2, most pellets miss at 10 m), so it feels weak.
  - l_anchor: 16 shots / 2.65 s.
  - qlink: 1.55 s.
  - m_axe: never drops the frozen man, because the 1.5 m knockback pushes him out of its 3.0 m reach. This is a bot artefact.
  Balance was not changed.

## Perf (PERF_CHECK=1 tools/perf_report.sh 0 1 2, run once at the end)
LOW draws=71 prims=138k (death 110) OK. MED 93 / 243k (death 141) OK. HIGH 106 / 326k (death 158) OK. AIR LOW, MED and HIGH: PASS.
