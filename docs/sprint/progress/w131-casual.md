# w131-casual progress log
GOAL: casual play + HERO MODE (plan line 131): easy default, save anywhere, hero mode from title+pause, free-roam activities, reload swap, arsenal bar 44px, CARRIED ring; tests by real touch.
DONE:
- 07:38 started, read docs. Survey: EASY is already the default (Difficulty.default_mode, mercy pickups, hurt aim); WeaponDefs.hero_mode existed but NO UI set it.
- code (all W131_OLD=1 = old): scripts/ui/arsenal.gd BAR_H 78 (bottom bar rects); scripts/ui/weapon_wheel.gd CARRIED wedge (carried_list, carried_shown);
  scripts/player/player_weapon.gd RELOAD with reserve 0 -> _auto_swap; NEW scripts/progress/casual_w131.gd (CasualW131: HERO MODE switch + HERO power row,
  roam_spot / place_after_continue, ACTIVITIES page ACTS + start_activity); hooks: hero_power.gd f(), ui_settings.gd hero_mode (gameplay/hero_mode),
  progress.gd roam_pos ([roam] pos, saved on pause, CONTINUE places hero), hud.gd: hero_mode card (title row y482 h80; pause last row EXTRAS|HERO MODE),
  EXTRAS (pause) first card ACTIVITIES -> page of act_* cards (more_items), more_back returns to EXTRAS.
- tests: tests/test_casual_w131.gd (hero, save anywhere), _b (reload, arsenal bar, CARRIED ring), _c (activities page, range, race by GAS).
- old tests updated for the CARRIED wedge (+ carried_shown()): test_weapons_v3 (3 checks), test_weapon_ui_v3 (1), test_weapon_roster (1).
- 08:30 HERO MODE moved into EXTRAS (title + pause) for test_menu_cut; CARRIED wedge first and only with a class of 2+ (test_director_round4_b); action 28 base narrower (GEAR text).
  All 3 tests PASS; W131_OLD=1 fails every part. Old tests PASS: weapons_v3, weapon_ui_v3 (alone; its scroll timing fails under load also on OLD), weapon_roster,
  arsenal_w128, director_round4_b, menu_cut, touch_audit, touch_audit_menus, touch_buttons_r7, snake_combat, weapon_cards, weapons_depth. Frames looked at (title, pause, arsenal, wheel, activities, range).
  HANDOFF section written.
NEXT:
- done (report sent). Integrator: run the airfield MED/HIGH gate (my run was stopped at the 30 min background limit after AIRFIELD LOW PASS).
DECISIONS:
- HUD ids: hero_mode, acts_open, act_range/act_arena/act_parkour/act_drift/act_race/act_stunt. CasualW131.hero is the switch; tests that set WeaponDefs.hero_mode directly keep old power numbers.
- Note: the testarea agent added TestAreaData; parallel test runs share user:// - run with own XDG_DATA_HOME.
TESTS AND PERF:
- PERF_CHECK=1 perf_report 0 1 2 (one run): LOW draws 71 total 92 death 107 OK; MED 95/126 prims 274k death 144 OK; HIGH 111/146 death 161 OK; AIRFIELD LOW PASS, MED/HIGH not reached (run stopped by the time limit). UI-only change, no 3D draws added.
OPEN PROBLEMS:
- flight rings / snake races not built here (w131-testarea builds air + snake courses).
