# w130-ci-apk: CI watch and phone APK for wave 130

## Round 1 (CI 46227539333 on 1d184c7)
- Green: Three.js, Unreal, visual QA, shards 0, 1, 2, 4, 5. Red: shard 3.
- Shard 3 FAIL (both attempts): `test_hunters_w130_b` "[old fails] out of sight the hunters go where he was last seen, not through the walls at him"
  (attempt 1: cos to last-seen 0.60, to hero 0.89, 6 samples; retry: 0.46 / 0.48, 199 samples).
- No test passed only on a retry in this run.
- REPRODUCED locally (DejaVu fonts.conf, own XDG_DATA_HOME): 0 samples (FAIL), then a probe that logged each sample: run 3 FAIL 0.58 / 0.77 (69 samples).

### Cause 1 (GAME): a searching hunter walked the flank angle past the spot
- Probe per kind: hound n=28 cos to spot 0.60 / to hero 0.93, stalker n=37 0.62 / 0.78. cos 0.60 = cos 53 degrees: `Operative._move_aware`'s
  "no sight line for FLANK_AFTER (2.5 s): come in at an angle" (0.6 forward, 0.8 sideways) was still on while the target was the hunters' SEARCH POINT
  (`Hunters.search_target`), so the hunter veered 53 degrees off the spot (left or right by a coin flip, so a run was decided by 1-2 bodies' flip).
  The same for the camping flank (a search point never moves, so after camp_s it "camps" and the hunter is sent round it), cover (from an empty spot)
  and the Specialist orbit / stand-off roles (flanker orbits 11 m round the spot, sniper / walker keep their distance from it).
- FIX: `Drone.searching` (true in the frame the target is the search point). Then `Operative._move_aware` walks straight to it (leaves cover), the
  camp flank is not assigned, and the orbit / stand-off Specialist roles use that straight walk. Pounce, blink, net and the bosses' moves are untouched.
  Switch `W130CI_OLD=1` = the old flanking walk.
- After (b, all runs with samples): cos to spot above cos to hero in 10 of 10 runs (0.51-1.00 vs 0.24-0.88), e.g. 0.86 / 0.79 (273 samples),
  1.00 / 0.75 (79). Before: 2 of 5 runs with samples failed.

### Cause 2 (TEST): part B's street run often has nothing to measure
- The sample needs the spot and the hero more than 25 degrees apart seen from the hunter. In part B the hero runs straight down the street away from
  hunters behind him, so the spot and the hero lie on one line (probe: 0 to 5 degrees): 0 samples in 4 of 13 local runs (with and without the fix),
  W130CI_OLD 0 and 4 samples. The check then fails with nothing measured.
- FIX: the check moved (same text, same threshold `samples >= 8 and to_lkp > to_hero`) to `test_hunters_w130_d`, the corner scenario built for it
  (its header already said the hunter must head for the corner). There: 1.00 / 0.84-0.86 (43-55 samples) 4 of 4; W130H_OLD=1: 0 samples, FAIL
  (the old code has no lost phase). Part B prints its street figures still.
- Open, seen only here under 3 parallel tests: "no hunter appeared in view" failed 3 times in 14 local b runs (pouncer 31 m; sentinel 70 m;
  striker 33 m + sentinel 41 m at one tick), not on the runner. Not chased in this round.
- Other tests after the fix: test_ai_tactics2, test_enemy_tactics, test_cover_takedown, test_enemies, test_combat_feel, test_factions_wanted,
  test_hunters_w130 / _c / _d, test_stealth, test_stealth_missions, test_verb_bosses PASS.

## Round 2 (CI 46231861528 on fcd9b77)
- Green: Three.js, Unreal, visual QA, shards 2, 4 (and the round 1 hunters fix: test_hunters_w130_b / _d in shard 3). Red: shard 1.
- Shard 1 FAIL (both attempts): `test_energy_destructive_scene` "a real car is parked in the street for the fire" and "the burning field damages a real car
  standing in it (0 hp lost, 0 ticks)". It was already FLAKY in round 1 (failed, passed on the retry; not reported there).
- REPRODUCED (1 of 3 local runs) with a probe that printed the vehicle list before the napalm car: size 6 = cap 6 (MED cap 5 + one outside the cap),
  and the farthest car was the wave 130 hunters' police helicopter `h_police` (air_puppet, outside the cap). `_release_farthest` freed it, `_fixed_n`
  fell to 0, the cap to 5, the list was 5: still full, `spawn_parked` returned null.
- CAUSE (GAME): `VehicleManager._release_farthest` chose among ALL vehicles, also those outside the cap (fixed armour-site tanks, called cars, air
  puppets, enemy tanks, the hunters' helicopter). Freeing one of those frees no slot (the cap shrinks with it), and it pulled the hunting helicopter or a
  mission's enemy tank out from under its owner. The same path is used by the shop fronts' kerb delivery and the garage / hover-bike summons.
- FIX: `_release_farthest` skips the vehicles outside the cap (`VehicleManager.outside_cap(v)`, the rule `_count_fixed` uses) and the held ones (`hold`:
  a mission's provided ride or target, which streaming never takes either). Switch `W130CI_OLD=1` = the old choice.
  The `hold` part: with only the cap part, `test_tankmis_w129` lost its provided tank once (the farthest in-cap car was the held mission ride,
  "the fight step begins with the hero in the provided vehicle" FAIL, W130CI_OLD PASS); with `hold` skipped too it passes 3 of 3.
- After: probe 3 of 3 (the helicopter at 821 m farthest, an in-cap car freed, cap stays 6); test_energy_destructive_scene PASS x3; 35 vehicle / tank /
  traffic / air / garage tests PASS (test_anim_w128 and test_tankmis_w129 failed one check each only under 3 parallel tests, both PASS alone or 2 at a time,
  test_anim_w128 the same with W130CI_OLD).

## Round 3 (CI 46235390007 on fe1689e): GREEN
- All 9 jobs green, no test passed only on a retry.
- Tests that passed only on a retry in the earlier rounds (not touched unless named above):
  round 1: test_energy_destructive_scene (fixed in round 2), test_airport_aircraft ("plane: pulling up with no throttle stalls it (23 m/s)"),
  test_melee_gadgets ("the decoy lands"), test_street_w124 ("a bus pulled in at the stop ... 0 stops in 170 s");
  round 2: test_terrain_world ("the hero walked out of the city to x 1060", SUV desert road), test_combat_feel ("a kill plays its confirm sound").
- APK: android.yml run 46238098778 (success), artifact 15301186316 android-debug-apk, 321 271 886 bytes.
