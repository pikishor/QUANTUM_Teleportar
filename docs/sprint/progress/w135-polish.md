# w135-polish progress log
GOAL: wave 134 leftovers: (a) LOW/MED city milky from air at some sun angles, (b) g_twinbore shotgun weak + shotgun family TTK, (c) LOW forest grass pop on start-from-rest / sharp turns, (d) lobby camera pulls to 1 m at stair door.
DONE:
- started, read docs.
- (b) shotguns: scripts/player/shotgun_w135.gd (ShotgunW135: twin bore spread 0.09->0.05, power 1.15->1.3, falloff 9->12; sawn spread 0.095->0.07), hook weapon_defs.gd line 572;
  pellet pattern dense in the middle (player_weapon._aim_ray dense); knock once per blast after all pellets (weapon_mech._push_once / after_blast; was per pellet and moved the man out of the rest of the blast).
  test tests/test_shotgun_ttk_w135.gd: new PASS (median 0.52 s), W135S_OLD=1 FAIL 4.
- weapon regressions PASS: balance2, weapons_v3, weapon_cards, energy_weapons_w134.
- (c) vegetation: scripts/terrain/vegetation_world.gd (W135G_OLD=1 = old; renamed from W135V_OLD by the integrator): _ahead() counts acceleration + a START prefetch along the car's/hero's facing below 8 m/s
  (START_ACC_CAR 6, FOOT 2); a FAN of stretches when turning (FAN_K 0.6 x turn peak x T, max 1 rad; low layers always >= 0.3 rad above 8 m/s); test hook
  VegetationWorld.test_hold (refill runs sync, held N GAME s). Test tests/test_popin_turns_w135.gd (start hold 1.0, turns 0.8): new 0/0, OLD 23/63.
- (d) camera_rig.gd: CameraRig.lobby_old() (W135L_OLD) added, no fix yet. Test tests/test_lobby_cam_w135.gd: old FAIL (hero hidden 10-22 % of samples, 4 grey-wall samples).
- (d) FIXED: CameraRig._shoulder_swap (indoor only: right / middle / left shoulder by free arm length, SWAP_GAIN 0.45, SWAP_RATE 5). lobby test new PASS (hidden 0-3.5 %).
  camera regressions PASS: device_fixes, hud_camera_final, interiors_world, rooms_w122, w128_ci.
- (a) weather.gd: air_light / air_light_k (W135H_OLD=1 old): from the air the haze light follows the roof light (sun energy x sun height + 0.35) / noon, x AIR_DIM 0.6, blended 30..90 m.
  tests: air_clear_w134.gd _sun_hours (veil <= 0.25 at 7.5/9/12/15/17 h) at 150 m always, 400 m in new tests/test_air_city_w135.gd (LOW) / _b (MED).
  frames docs/sprint/review_w135/polish_air_low_*.jpg.
- air tests PASS: air_clear_w134 / _b, air_city_w135 / _b; W135H_OLD=1 air_city FAIL 2 (veil 0.41/0.46). Frames done (also MED 17 h, LOW noon 50/150/400). Lobby frames polish_lobby_*.jpg.
- HANDOFF section "Wave 135 POLISH" written.
- perf run 1: LOW OK draws 68/89 death 108; MED OK 93/124 death 142; HIGH OK 106/141 death 157; AIR LOW/MED PASS; AIR HIGH cut by my shell time limit; run 2 (tier 2): HIGH OK 106/141 death 157, AIR HIGH PASS (heli 139, flight 131 draws).
NEXT: done (integrator: full suite). lobby cam, (c) grass pop, (a) air haze, perf at end.
DECISIONS:
TESTS AND PERF:
OPEN PROBLEMS:
  Open: test_air_clear_w134 now takes about 2 min of wall time on this loaded box (runner cap 140 s); the 400 m part is in test_air_city_w135 instead.
  Open: fan refills cost up to ~1.5x buffer instances while turning fast; the lobby camera's swap takes 0.2 s (a few faded samples remain).
