GOAL: independent review of wave 135 (enemy looks, vehicle looks, polish: haze/shotgun/grass/lobby) by finger at LOW and MED, phone aspect; fix findings with checks failing on old code.
DONE
- (start) read ROUND7, ROUND6 rules, HANDOFF, w134 critic log/review.
NEXT
1. Write tests/dev_w135_critic.gd (based on dev_w134_critic.gd): phases foes, vehicles, traffic, air, twinbore, stairs.
2. Run LOW and MED rendered at 1200x540, look at frames, write docs/sprint/review_w135.md.
3. Fix findings (switch W135CR_OLD=1), checks tests/test_critic_w135*.gd.
4. Perf gate once at the end.
DECISIONS
- switch W135CR_OLD=1 = every critic fix off. Frames to docs/sprint/review_w135/critic_*.jpg; scratch in scratchpad.
TESTS AND PERF
OPEN PROBLEMS
- (17:55) tests/dev_w135_critic.gd written (phases foes, look, veh, traffic, air, twin, stairs; C_Q C_FOES C_VEH C_LOOK C_SHOTS). Runner: scratchpad cr/run.sh Q PHASES TAG. Smoke run OK.
  First signs: sawn at 10 m ALIVE after 10 blasts (foe not frozen, moves); heli frames 1-2 camera hidden behind a building wall. Full LOW + MED runs started 17:55 (logs cr/r_low.log, r_med.log).
- (18:05) two rendered runs in parallel = OOM (each Godot 6-7 GB): LOW killed after 18 foes. MED continues alone; LOW later with C_FROM=18 (added C_FROM + mem notes to the probe).
  LOW foes 1-18 (all EnemyManager types so far): all DROPPED, no foe under ground; frames look OK.
  Minor finding: switch W135V_OLD is used by BOTH w135-vehicles (near cars, promote) and w135-polish (vegetation refill).
- (18:40) rendering is ~35-80 s per foe: foe NUMBERS now headless (cr/runh.sh, logs r_hfoes*.log, r_hidle.log), frames from a rendered subset.
  Headless LOW: 24 EM types + 25 roster + 30 foe/alien species + 7 auth/merc fought. All small/medium foes DROPPED (0.2-7 s carbine); bosses/titans ALIVE after 12 s by design
  (VerbBoss armour 0.1 until the verb; bulwark shield stops all). Water foes (sea_leviathan, reef_lurker, kraken_arm, sand/dune burrowers) under ground on a street spawn: context, not a bug.
  idle phase (hero does not fire 10 s): every awake foe comes at / shoots the hero (first hit 1.25-9.5 s). No bug found in fights.
  twin headless: twinbore 5 m 0.3 s, 10 m 1.1 s (2 blasts), sawn 10 m 2.35 s: OK. (smoke rendered sawn 10 m ALIVE = slow-frame artefact, foe knocked to 16 m.)
- (18:42) rendered LOW run (foe subset + look,veh,traffic,air,twin,stairs) running -> cr/r_low.log, frames cr/frames.
- (19:20) FOUND+FIXED 1: EXIT off a bike/scooter/quad stopped against the street glass LIFT cabin stepped the hero THROUGH the cabin wall (VehicleManager._exit_point only asked
  is_inside_building, and used the first side even when all were refused). Fix (vehicle_manager.gd, hook "w135-critic", switch W135CR_OLD=1): _exit_clear (ray seat->spot on L_WORLD
  + capsule overlap), 6 more spots, else onto the car's roof. Check tests/test_critic_w135.gd (fingers): new PASS 60/60, W135CR_OLD=1 FAIL 3.
- Other: big black "breach" marks (BlastMarks.breach, wave 113) on shop glass after foe rockets look crude (to judge in frames); tank/plane have no GAS (stick drives?) to verify.
- (19:35) rendered LOW run done (1842 s): frames cr/frames/critic_LOW_*. Air 150/400 m at 8, 12.5, 17.5 h: no milky city (17.5 h dark dusk). Stairs: floor 1 reached in 2 hotels;
  after a look swipe on floor 1 the view is a flat grey wall with the hero hidden (old w134 item, not fixed). Heli climbing next to a tower: heli out of frame at 16-43 m.
  MED rendered run started (cr/r_med2.log) with the marks dump after the foe fights.
- (19:20) FOUND+FIXED 2: blast wall marks hung in the air (2-4 m black "broken windows"/breaches, cracks, soot beside lamp poles, kiosks, facade edges: wall rays hit pooled
  PropColliders / facade edges). Fix: BlastMarks.wall_fits (4 corners must touch a wall; switch W135CR_OLD=1 = FIT_W135 off) used by the blast wall loop and StructureDamage
  window/chip/breach; BlastMarks.placed_xf (slot transforms, tests). Check tests/test_critic_w135_b.gd (rocket by finger x16): new PASS (5 wall marks, 0 hang), OLD FAIL (13 of 19 hang).
- (19:45) FOUND+FIXED 3: a helicopter beside a tower, lifted by finger: the tower cut the chase arm to 27 % while the lens stayed 6 m over the rotor looking level: heli off screen
  for the whole climb (rendered heli_1/_2 frames). Fix CameraRig._short_arm_tilt (driving only; switch W135CR_OLD=1). Check tests/test_critic_w135_c.gd: new PASS, OLD FAIL (off 10/10).
- (19:40) related tests PASS on the new tree: vehicles, vehicle_logic, vehicle_roster, controls_w118, critic_w120, bridges_harbour_boats, director_fixes_a, garage, critic_w134, _b,
  blast_arsenal, blastfx_w128, blasts_liquid_damage (after allowing a mark's part under the street), critic_look_w113, damage_everywhere, vfx, hud_camera_final, device_fixes,
  vehicle_look_w135, air_w126, helis_w125, critic_w135, _b, _c. touch_audit: FAIL 4 / engine crash under 3 parallel Godots, then PASS alone (old code PASS too): flaky under load, recheck at end.
  Review doc written: docs/sprint/review_w135.md (fill MED + perf). Sheets copied to docs/sprint/review_w135/critic_*.jpg.
- (20:11) MED run (old code, killed by its 3000 s cap after stairs 1) + MED after-fix run (cr/after): 0 of 5 wall marks hang, exit lands beside the lift cabin, heli on screen.
  Sheets critic_MED_*.jpg + critic_MED_after_fixes.jpg. Perf gate run 1 of 1 started 20:11 (cr/perf_critic.txt). NEXT: fill perf in review doc, HANDOFF section, report.
- (20:55) PERF (run 1 of 1): LOW 71/92 death 110 OK; MED 93/124 death 141 OK; HIGH 106/141 death 157 OK; AIR LOW/MED/HIGH PASS.
  Final tree: touch_audit PASS (alone), critic_w135, _b, _c PASS. HANDOFF section "Wave 135 CRITIC" added. DONE: report delivered. Nothing committed.
