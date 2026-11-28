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
NEXT:
- wanted bot again on a street (old bot faced a wall): hunters filling the camera (frames wanted_03/06/09: a blue stalker and a dark body right in front of the camera, last frame fully blocked)
- MED draws at the airfield/country (161-171 in my walk) vs W130_OLD
- (done) write tests/bot_w130_critic.gd (fingers; C_MODE=walk|drive|wanted|perf), frames in scratchpad c130/
- judge frames, list 8 defects, fix, tests/test_w130_critic.gd (W130C_OLD=1 = old)
DECISIONS: switch W130C_OLD=1
TESTS AND PERF:
OPEN PROBLEMS:
