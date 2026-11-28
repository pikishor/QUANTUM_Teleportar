# w130-hunters progress log
GOAL: plan line 130, enemies that find the hero (search last known position, open-world spawns, never in view, heli at L3, night kinds, calm down, no stuck); tests by real touch.
DONE:
- scripts/enemies/hunters.gd (class Hunters, child of Wanted): lkp + search ring + drift, spawn_point/in_view/area_in_view, terrain spawn points, police heli puppet (L3+), night types, calm-down at heat 0. Switch W130H_OLD=1 = old.
- hooks: drone.gd (search_target; reinforce limit PLAY_HALF; drones over terrain; friendly no suspicion), enemy_manager.gd (spawn_point for reinforcements + squad call, L1 sends 2, night_type), wanted.gd (creates Hunters, spawn points), vehicle_manager.gd (_hunter_spot for patrol + cop), tank_crews.gd (no in-view spawn, wanted crews hold fire at heat 0), city_events.gd (ambush/drop not in view).
- tests: hunters_w130_lib.gd, test_hunters_w130.gd, _b, _c; bot_w130_hunters.gd. HANDOFF section written.
NEXT:
- (done) perf gate once at the end; report.
DECISIONS: Hunters.on / W130H_OLD; meta hunter_heli on the heli Vehicle; Hunters.spawn_rejects counter; Vehicle metas calm_t on calmed drones.
TESTS AND PERF: new: A PASS, B PASS, C PASS. OLD: A FAIL (L1-L3 never, timeout), B FAIL 3 (L1, search cos, 13 in view), C FAIL 4 + timeout. test_factions_wanted, test_stealth, test_city_events, test_tank_arms_w127 PASS.  PERF (PERF_CHECK=1 perf_report 0 1 2, airfield part cut off by my shell timeout): LOW draws=69 total=90 death=109 OK; MED 98/129 death 148 prims 274k OK; HIGH 109/143 death 161 OK; air_perf.sh 0 PASS (worst 108 tank9).
OPEN PROBLEMS: test_ai_tactics2 stuck flake not reproduced (10 runs incl. 3-way load, all stuck 0); ambush near missions not done.
