# w130-critic progress log
GOAL: independent review of wave 130 (life + hunters) with a finger-only bot; 8 worst defects; fix most severe first, each with a check failing on the old code.
DONE:
- read ROUND7, PLAN, ROUND6 rules, HANDOFF tail (w129 critic/integrator, w130 hunters/life).
- review bot godot/tests/bot_w130_critic.gd (C_MODE=walk|drive|wanted|dense, C_HOUR), dev probe tests/dev_w130c_probe.gd (who hurts the hero). Frames in scratchpad c130/.
- walk day MED + night LOW done. FOUND D1: DUNE MAW (alien burrower, AlienWorld._ring_point) spawns at the airport / army base: hero hurt 30 hp from 10 m below every ~10 s while walking, DECOHERED at the terminal in normal play.
- FIX 1 (D1) scripts/world/critic_w130.gd (class CriticW130, switch W130C_OLD=1): alien_may_seed (AlienWorld._ring_point, RosterDirector._ring_point), roam_event_may_go (RoamEvents._place). test_w130_critic part aliens: OLD FAIL 3/3 spots (11/6/8 put on the field, 4-11 bites, hero died at the terminal), NEW PASS.
- FIX 2 (D2) CityEvents: city_event_may_spawn (no street event while hero out of the city) + event_hero_took_part (ambush success only within 90 m). Found by heat trace: ambush resolved success while hero 300 m away at the base -> heat 1.0 -> w130 hunters killed him. part events: OLD FAIL (6 events 280-350 m away, heat>0), NEW PASS.
- FIX 3 (D3) police heli flew through towers: Hunters._tick_heli + _send_heli use CriticW130.roof_clear. part heli: OLD 21-23/120 samples inside a building (28 m under a roof), NEW 0/120.
- FIX 4 (D4) striker self-blast gave the HERO kill heat (Drone.die): Drone._self_blast. part striker: OLD heat 0.60 + 2 hunters, NEW 0 / 0.
- FIX 5 (D5) hunters drawn inside the camera lens: scripts/enemies/lens_guard.gd (child of EnemyManager, priority 200 after CameraRig 100) + Drone.set_cam_near; CAM_HIDE 2.2 m. part camera (sampled by a priority-1000 node = what the frame draws): OLD 379/743 frames inside 2 m (closest 0.62), NEW 0/647. Pre-existing (W130H_OLD=1 also 264/900).
- events fix narrowed: took-part rule only for ambush, EVENT_PART_R 160 (test_city_events_live PASS again).
- FOUND not mine: test_enemies FAILS 2 (heat<1 no reinforcements; heat decay) with the w130-hunters change (W130H_OLD=1 PASS): L1 now sends hunters by design.
- tests split: test_w130_critic (camera, striker, heli), _b (events), _c (aliens); W130C_SKIP per-fix switch; striker fix keeps Game.quiet reset.
- HANDOFF section written. test_hunters_w130_b flaky with and without my fixes (see HANDOFF).
- regressions PASS: hunters_w130, hunters_w130_c, city_events, city_events_live, alien_world, enemy_roster2, new_enemies_bosses, world_roam, free_roam_world.
- final evidence: test_w130_critic OLD FAIL 3/3 [old fails] (camera 314/693, striker heat 0.30 + 2 hunters, heli 50/120 54 m under a roof), NEW PASS; _b OLD FAIL 2 (6 far events, heat 5.00 at the base), NEW PASS; _c OLD FAIL 3 (11/7/7 put there, 4-6 bites), NEW PASS.
- wanted2 frames looked at (scratchpad c130/wanted2): troopers readable at 5-10 m, nothing in the lens; calm frame clean.
- perf gate started (scratchpad perf.log).
- PERF (1 run): LOW 69/90 death 108 OK, MED 95/126 death 145 OK, HIGH 111/146 death 161 OK; AIR LOW PASS, MED PASS, HIGH run did not finish (after tank9 boarding; views measured under budget) -> exit 1. HANDOFF updated.
NEXT:
- DONE: report sent. (integrator: rerun the HIGH airfield gate)
- wanted2 bot frames (lens guard, heli) -> look; then perf gate once; final old/new runs of a/b/c; report
- full test_w130_critic old/new; regressions: hunters a/b/c, enemies, city_events(_live), alien_world, world_roam, free_roam, enemy_roster2
- frames: wanted bot (lens guard), HANDOFF section, perf gate once
- wanted bot again on a street (old bot faced a wall): hunters filling the camera (frames wanted_03/06/09: a blue stalker and a dark body right in front of the camera, last frame fully blocked)
- MED draws at the airfield/country (161-171 in my walk) vs W130_OLD
- (done) write tests/bot_w130_critic.gd (fingers; C_MODE=walk|drive|wanted|perf), frames in scratchpad c130/
- judge frames, list 8 defects, fix, tests/test_w130_critic.gd (W130C_OLD=1 = old)
DECISIONS: switch W130C_OLD=1
TESTS AND PERF:
OPEN PROBLEMS:
