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
