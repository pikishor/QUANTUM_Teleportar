# Wave 136 independent review (w136-critic)

The bot used only fingers in the real main scene, as a phone would (Game.force_touch, CrateReveal._quiet = 0, InputEventScreenTouch/Drag through Input.parse_input_event: the stick, view swipes, FIRE, ENTER/EXIT, GAS, UP, FLY, a finger on the minimap, ZOOM, CLOSE).
Probe: `godot/tests/dev_w136_critic.gd` (extends the w135 probe; phases walk, drive, fly, bank, slope, map, skiff, foes, veh, stairs). Rendered at 1200x540 (the phone's aspect), Vulkan mobile renderer, LOW and MED, each group in a fresh process (lavapipe grows to 7-8 GB RSS; the engine's own static memory stays ~570 MB and video ~270-330 MB, so it is not a game leak).
Frames: `docs/sprint/review_w136/critic_*.jpg`. Switch `W136CR_OLD=1` turns off every fix of this review.

## Fixed (each with a finger check that fails on the old code)
1. **River water in the air at HIGH TARN.** The head of the HIGHLINE RIVER (x ~800, z ~-2600) hung as a ribbon of water up to 24 m over the slope (critic_tarn_before_after.jpg: old / w136 / fixed). `WaterLayout.carve` lets a lake "only dig" with `min`, and the tarn bowl dug under the river's own channel; `surface_at` then said "water" 21 m above the ground, so a hero who walked in was lifted into the air by the swim spring. The w136 bank widening made it wider: a strip side with no wet bank inside the cap still widened to the cap (2.6 x half width + 2 m) over falling ground (48-58 hanging edges).
   Fix: the lake bowl never digs under a river's bed and banks outside the lake's water (`WaterLayout.carve`); `WorldLookW136.bank_widths` keeps the old 1.12 x half width when no bank is found and adds no pad over a crest. Check `tests/test_critic_w136.gd` (hero walks by stick into the river below its head): new PASS 3/3; old FAIL 3/3 (6 points up to 23.7 m over the ground; 63 of 974 widened sides hang, worst 45.3 m; hero lifted 14.9 m).
2. **The empty skiff.** Wave 136 remodelled the skiff as an open hull with two bucket seats, a low windscreen and a wheel, but `SeatPose` has no seat for cls hover, so the hero was hidden: the skiff raced down the street with both seats empty and the wheel turning by itself in full view of the chase camera.
   Fix: `SeatPose._skiff136` (front seat, hands on the wheel, yoke style so the hands turn with the stick; only with the w136 model). Check `tests/test_critic_w136_b.gd` (walk by stick, ENTER, stick, GAS, EXIT by finger): new PASS 10/10; old FAIL 2 (not seen in the seat; driven unseen). Frames: critic_skiff_before_after.jpg (top: old, empty seat; bottom: fixed, the hero's head over the seat back).
   Related tests PASS: world_look_w136, water_world, terrain_world, reach_w120, landscape_dressing, buildings_w134, stairwell_w136, vehicle_look_w136.

## What was played (LOW and MED, 1200x540)
- **City streets** by stick, view swipes, 9 h and 18.3 h; **drive** a sedan by GAS and stick down the x = 0 avenue (critic_LOW_drive_map.jpg, critic_MED_drive_map.jpg).
- **Map**: a finger on the minimap opens it; ZOOM 1 / 2 / 4 and CLOSE work.
- **Fly** by FLY + UP over the city, the HIGHLINE peak (-180, 560, -2940) and the biggest river stretch (HIGHLINE point 179) at 150 and 400 m, 9 h and 18.3 h (critic_LOW_air.jpg, critic_MED_air.jpg).
- **River bank** walk along the HIGHLINE and a **mountain slope** climb by stick: 49-68 m climbed, no snag (critic_LOW_ground.jpg, critic_MED_ground.jpg).
- **Fights** (carbine, swipes + FIRE, 8 s): EM overseer, bulwark, skimmer (verb bosses: alive by design), EM brute 4.6 s, stalker 0.8 s, mountain titan 7 s, shield bearer 3.4 s, broodmother 4.8 s, storm drake 4.6 s, hive grunt 0.8 s. No foe under the ground or floating (critic_LOW_foes.jpg, critic_MED_foes.jpg).
- **Vehicles**: sedan, van, rover, skiff: walk, ENTER, GAS / stick, EXIT by finger; all seat and move (critic_LOW_veh_stairs.jpg, critic_MED_veh_stairs.jpg).
- **Stairs**: through the glowing door and up to floor 1 by stick.

## Grades (A good, B fair, C poor)
| Area | Grade | Why |
|---|---|---|
| River bank close up (w136 banks, wet edge) | A- / B+ | Reads as water in a bed with a wet margin. |
| River from 150 m | B | A pale grey line; little sparkle or colour. |
| HIGH TARN / HIGHLINE head | B+ (was C) | No longer hangs in the air. |
| NORTH CREEK under the HIGHLINE | C | Runs at surface 2.8 into a 45 m slot canyon, crossing under the HIGHLINE like an aqueduct (~100, -1800). |
| EASTWATER fall pools | C | Stepped pool slabs float below the fall (1991, 57) (critic_open_water.jpg). |
| Mountains from 150 m | B- (MED) | Soft and blurry. |
| Far forest / terrain | B- | Flat colour, little relief. |
| City from the air | B+ | Clear; the skyline is all about one height. |
| Street drive | B | Fine, but a stunt ramp (flat blue wedge, no texture, no collider) stands on the avenue at (0, 0, 216); the chase camera ended inside it in the LOW and MED drive frames. |
| Skiff | B+ (was C) | Open hull, the hero now in the seat. |
| Rover | B+ | Closed pod, clean. |
| Van | C+ | A plain white box. |
| Storm drake | C | Big flat blue blocky shape (AlienKit not rebuilt). |
| Broodmother | C | Toy-like cartoon beside the realistic city. |
| Bulwark boss | C | New body, but still carries the flat hex shield card (Specialist._build_shield QuadMesh, scaled 2x). |
| Stairs floor 1 | B- | The crane view looks down on flat grey walls. |

## Found, not fixed
- NORTH CREEK slot canyon / aqueduct crossing; EASTWATER stepped floating pool slabs; waterfall pools and a road bench beside the HIGHLINE dig 3-4 m under the water line (the reason test_critic_w136 check 1 allows depth + 3.5 m).
- Stunt ramp 3 of `FreedomData.RAMPS` at (0, 0, 216) on the avenue: flat untextured, no collider; the camera went inside it in rendered drives (a headless repro showed 0 inside-frames, so the camera side is not proven).
- Bulwark's hex shield card; storm drake and broodmother art.
- The ORACLE subtitle box overlaps the FLY chip (HUD, w137 domain).
- A floating "GROUND" label in look frames: most likely the TowerLift LiftFloor label while the hero stood in a tower lot.
- Stairs: the second hotel failed in the LOW render only (passes headless): probe flake.
- test_anim_w128 feet-drift check is flaky (h_scout / t_heavy) under load; it also fails with W136CR_OLD=1, so not from these fixes.
- MED repeats LOW: foes the same (EM brute 3.6 s, titan 7.4 s, shield bearer 2.0 s, storm drake 4.2 s, hive grunt 0.6 s; the three verb bosses alive), sedan / van / rover / skiff all ENTER, GAS 19-21 m, EXIT; both hotels reach floor 1 (so the LOW stairs miss was the probe). The high slope at 300 m is a flat white snow plane with no texture or relief at hero height (critic_MED_ground.jpg, B-).

## Perf
PERF_CHECK=1 tools/perf_report.sh 0 1 2, run once at the end with no other render: LOW draws 78 / total 100, 139k prims, death 112, OK. MED 99 / 131, 278k, death 147, OK. HIGH 116 / 153, 391k, death 168, OK (roster=3 in the scene). My shell's own time cap cut the AIR part of that run, so tools/air_perf.sh ran per tier on its own: LOW, MED, HIGH PASS. The fixes add no draw. No limit raised, no test weakened. test_critic_w136 and test_critic_w136_b PASS again on the final tree.
