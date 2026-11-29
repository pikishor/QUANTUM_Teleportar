# w131-critic progress log
GOAL: independent review of wave 131 (casual / HERO MODE / TEST GROUNDS) by a finger-only bot, then fix the 8 worst defects, each with a check failing on old code.
DONE
- 10:27 read ROUND7, PLAN, ROUND6 rules, HANDOFF w130/w131.
- 10:50 wrote tests/bot_w131_critic.gd (C_PHASE=start,acts,ta; finger-only, frames to C_OUT). First run had a parse error (fixed).
- FIX 1 TEST GROUNDS unreachable in an ordinary game: ACTIVITIES card act_testarea (CasualW131.GROUNDS_ROW, grounds_card, start_activity). Check tests/test_critic_w131.gd part 1 (W131C_OLD=1 fails 'has a TEST GROUNDS card'; new PASS 8/8).
- FIX 2 grounds panel/END buttons 34.7 px (tabs 31) -> 44.4 px: TestArea.TOUCH_H 82, spawn page 6 (_page_n). Check tests/test_critic_w131_b.gd (old: 31.2 / 34.7 px FAIL; new PASS).
- NOTE: A.shot hangs headless: never set W131C_SHOTS in tools/test.sh runs. Two bots + a test at once = OOM kill: one bot at a time.
- FIX 3 street contract offers followed the hero onto the grounds (CONTRACT HACK NODE 248 M + GPS route over the range; test: ELIMINATE OFFICER 115 m off the hub): Contracts._on_grounds in _can_offer and _tick_offered. Check test_critic_w131_b part 3 (old FAIL, new PASS).
- FIX 4 station panel lay over PAUSE/MORE/weapon (touch shield ate PAUSE) and stayed on layer 72 over the pause menu/map (a pause card tap pressed a station button): TestArea.top_free + 3 cols + tabs in title row + _sync_layer. Check test_critic_w131_b part 4 (old 4 FAIL, new PASS).
- FIX 5 after END the hero stood 7.5 m out with _quiet set (cleared only past 7.5 m): walking straight back to the kiosk (0.3 m) never reopened the panel. _end_run no quiet. Check test_critic_w131_b part 5 (old FAIL, new PASS).
- FIX 6 range START faced the gap between plates (bot: 300 shots 0 hits ACC 0%): START faces + aims the camera at the 10 m plate (_aim_first). Check test_critic_w131_b part 6 (old 0/15 hits, new 3/15).
- 12:xx bot run ta phase relaunched with fixes (s2), acts phase pending (killed by OOM earlier).
- FIX 7 ACTIVITIES > TARGET RANGE kept the old heading: no target on screen (bot frame s1/08; check: 0 of 5 on screen facing S/E). CasualW131._face to the middle of the target fan. Check test_critic_w131 part 7 (old 0, new 4).
- FIX 8 snake / air courses had no finish: GATE 6/6 for 1.2 s then the clock ran on, no result. TestArea.done_t + best_course, strip DONE / BEST. Check test_critic_w131_b part 8 (old FAIL, new PASS).
- FIX 9 blast pad: GO left the hero facing the kiosk, the pad 62 m behind him (bot frame s2/08: no blast seen). go_station(blast) faces the pad; set_off turns the view (_face_pad). Check test_critic_w131_b part 9 (old 'behind the camera', new on screen).
- FIX 9b blast wall 2.4 m hid the pad even facing it (s3/04 frame): parapet 1.1 m (test_area_art, wh). Check part 9 now ray-tests the line of sight (old FAIL, new PASS).
- FIX 10 heli run strip END on DOWN's hit area (s3/07 frame): strip 175 px higher in air runs. Check part 10 (old FAIL, new PASS).
- spawn yard tabs read '> VEHICLE' (clipped): tabs 0.6 bw wide (with fix 2).
- s3 frames looked at: 17 acts page shows TEST GROUNDS card; 18 TARGET RANGE start shows 4 targets on screen (fix 7 visual OK); s3/04 blast frame showed the 2.4 m wall (led to fix 9b); s3/07,09,10 air strip over flight plate (fix 10).
- s4 frames: 03/04 blast pad now in view over the 1.1 m parapet; 07 heli strip clear of DOWN and the flight plate (it now sits over the top of the helicopter).
NEXT
- done: report handed back. Nothing committed.
DECISIONS
- switch W131C_OLD=1 = all critic fixes off; checks in tests/test_critic_w131*.gd
TESTS AND PERF
- PERF (exit 0): LOW 71/92 death 110 OK; MED 95/126 death 145 OK; HIGH 111/146 death 162 OK; AIRFIELD LOW/MED/HIGH PASS (HIGH worst heli 143).
- more regressions PASS: demo_menu, menu_cut, touch_audit, touch_audit_menus, free_roam_world, terrain_world, play_critic_w112, demo_god_w124, landscape_dressing, alien_world, snake_combat, weapons_v3, weapon_ui_v3, weapon_roster, hud_camera_final, activities, activities_live, airport_aircraft, director_round4_b, arsenal_w128, weapon_cards, weapons_depth, tankmis_w129, air_w126, _b, save_robustness, save_migration2, factions_wanted, real_fight, stealth. Under a running bot: test_integration timed out (3151 nodes ok), test_combat_feel timed out, vehicle_overlap failed once (both listed flaky in w130).
- test_critic_w131 (7 checks) + _b (19 checks) PASS; W131C_OLD=1: 2 and 13 FAIL. Regressions PASS: testarea_w131, _b, casual_w131, _c, touch_buttons_r7, missions_contracts.
OPEN PROBLEMS
- after LEAVE THE GROUNDS (bot had spawned an enemy + animals in the yard, CLEAR YARD) the hero arrived in the city at 1 star 'SPOTTED FOOT PATROLS' (s3/16); cause not traced.
- spawn yard: what is spawned appears behind the kiosk, out of view (s3/15).
- snake course: next gate hard to find (bot walked the grass, GATES 0/6; the marker sits high behind the top plates).
- found, not fixed: kiosk screens are blank glowing boxes; chapter objective + route chip ('NEAREST 3.8 KM') stay on the grounds; driving off the oval gives no off-track hint or reset; 'LAP IN A SUV'; title shows no HERO MODE badge.
