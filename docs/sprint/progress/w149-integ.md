# w149-integ: Wave 149 integration (main)

## Log
- Start: origin/main d13d3060. Branches: look 3c554ce5, autogfx 7fe7df98 (has look), speed 68adff35, play 58d63feb, freedom 6d313b7a (has look).
- Disk at start: 2.9 GB free. Godot only under flock /tmp/w137_godot.lock.
- Merged all five (442fac08). No deleted files. Audio folder 4,359 bytes under 27 MB. No WorldBake source changed (no rebake).
- test_w149: 25/26 at first. view_window failed: roof culling (look) against the lens wedge (speed). Fixed: update_streaming and late_view give roof clutter back; flat camera = no roof test; the test excuses a hidden roof piece only with its own line of sight. SnakeVerbs freed-target script error fixed (test_w149_zip_kick_freed).
- Start scene (15:24, clear, NEW GAME and FREE ROAM, new profile, real finger; tests/dev_w149_start.gd): LOW 80-99 draws / 111-126k tris; MED 105-136 / 207-251k; HIGH 110-125 / 261-290k. Memory: static +3 MB, video LOW 306 / MED 360 / HIGH 478 MB; title time about the same on all tiers (software renderer).
- Found there: MED/HIGH street stood navy (real shadow at 0.9 in a canyon) -> lighter shadow by day (test_w149_day_shade). ARSENAL paid twice at NEW GAME with a false "LEVEL 2" toast -> fixed (test_w149_new_game_payout).
- Views after merge (rendered tests): LOW ch3 eye 98, dome 136, dome broken 151, tower fall 96-134, arena 88-95, result card 249 -> city no longer drawn behind it (test_w149_card_world); MED street robbery/gang/crash 199-235k tris (was 281-290k).
- First ten minutes by finger (tests/dev_w149_owner.gd, owner2): title, EXTRAS > DEMO, CAPABILITIES, all 8 snake types + web shot, free roam, map, missions, driving. All work. First-launch notice moved off the toasts (test_w149_notice_lane).
- Next: import, perf gate (air), full suite, visual QA, docs.
- Perf gate on 2026-12-26 (before the last fixes) all OK with air views. Full suite: 572 files, 563 first try, 5 retry, 4 failed (director_round2_a: long prologue card, fixed; w140_drive: wall grind + set-up, fixed; w147_jobs_verbs: walker at a lamp post, fixed; w146_first_hour: time limit, passes alone 3 of 5). 116 affected files rerun: all pass (vehicle_logic on retry). Visual QA 27/27.
- Denied once by the built-in safety check: a command with `rm -rf` of a scratch XDG folder beside `bash -c`. Not retried; new mktemp folders used instead.
- Next: final perf gate, HANDOFF, owner guide, commit, push.
- Final gate on c40a7ec3 (final code): OK. Staged LOW 96/137,760, MED 123/229,227, HIGH 142/333,154; death 108/137/154; air worst 96/138,934, 121/166,778, 125/211,213. 116 affected files (all test_w149) pass on the final code. Start frames on the final code looked at (LOW, MED, HIGH).

## CI (stage after the push)
- CI run 51971555501 (54fd1dfe): 3 shards failed, each on both tries; every other job green (first hour, visual too).
  - test_w146_vehicle_hud (tank): PULSE was on the first frame and gone 14 s later. Behind it a real bug from wave 148: in a tank or boat PULSE was a WARP (130 m jump) and hid with a Vael at the hull. Fixed (Pulse._craft); the test judges PULSE by its own rule and uses it by finger.
  - test_w140_drive #4: passed or failed by whether the pool handed back the last ride's tank with its BACKING OUT state. Fixed in Vehicle.activate; a tank's first back-out lasts 1.35 s like the later ones. New test_w149_recycled_ride.
  - test_fps_w124: its "old windows" were trimmed by the wave 149 view wedge. Both sides of the height rule are now measured on the whole disc; limits unchanged, one check added.
  - W149C_OLD=1 = the old code of the two game fixes.
  - Perf gate on the fixed code: LOW 96, MED 125, HIGH 144 total draws, death 110 / 140 / 156, air views pass. test_w140_drive 3 of 3.
- Round 1 pushed (dd32607a): CI run 51984408023, every job green but shard 1: test_visible_amp_w142 (both tries). A race in the test: the collapse charge's shell is drawn on the physics step and the test waited two process frames (none on a fast machine; repeats every time with --fixed-fps 600). It now waits for the physics step.
- Round 2 also: test_vehicle_roster printed PASS although a script error skipped every drive, flight and landing in it (`process_mode` on NearTraffic, no Node any more). They run again (83 checks): the two in-air door checks now ask for the wave 137 rule (a bail-out), the tank readout has its coax row, the test pilot steers down the avenue, no enemies about. CasualW131.roam_spot no longer raises a script error for a stand-in player.
- 57 tests that use tanks, boats, PULSE or the back-out were run on round 1: all pass, test_tankmis_w129_b once over its time and then 4 of 4.
- OPEN: a pouncer's leap measures its distance flat, so it can bite a helicopter that hovers 36 m over it (specialist.gd _move_pouncer).
- Round 2 pushed (f1925f67): CI run 51993481749, every job green but shard 6: test_superhero_hero (both tries). Behind it a real, older bug: a menu opened in the middle of a landing roll or snake pose let the hero sink through the street for as long as it was open (the snake pose was added to the hips on every paused frame). Fixed in PlayerBody.update_view, new test_w149_pause_pose (12 m in 60 frames on the old code); the superhero test now waits for the roll to end before it pauses.
- Round 3 pushed (f2b9ace2): CI run 51999349614, every job green but shard 1: test_swing_w117 (a different check on each try). The test ran in the square headless window, where GRAB (a right-hand button, shown when a wreck is in reach) stands under the left thumb and took the stick finger; on an 844x390 phone it is mid-screen. The test now runs at phone size and checks that no right-hand button can stand under the stick thumb.
- Eleven more finger tests still use that square window (armour_w118, critic_w117, demo_fire_w1242c, helis_w125, hunters_w130_b, planes_w126, tanks_w127, testarea_w131, testarea_w131_b, w125_critic, w129_critic): the same thing could make them flaky.
