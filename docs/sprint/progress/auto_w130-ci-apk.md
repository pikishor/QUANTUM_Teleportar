# w130-ci-apk (done)

agent id a035c74a3a60cdb44, 362 events, first activity 2026-11-29T05:04:42.529Z, last activity 2026-11-29T07:38:11.623Z

## Final report

GREEN fe1689e APK https://github.com/pikishor/QUANTUM_Teleportar/actions/runs/46238098778 ARTIFACT 15301186316 321271886 CI on fe1689e (run 46235390007) is green: all 9 jobs passed and no test needed a retry. The android.yml build then ran on main and succeeded. Its artifact is android-debug-apk, not expired. After that I pushed one notes-only commit, deee046 [skip ci], on top. Round 1 (CI 46227539333 on 1d184c7): shard 3 failed. - Test: test_hunters_w130_b, check "out of sight the hunters go where he was last seen", failed on both attempts (0.60 vs 0.89 with 6 samples; 0.46 vs 0.48 with 199 samples). It also failed locally with the DejaVu fonts.conf. - Game cause: after 2.5 s without a line of sight, Operative._move_aware steers 53 degrees off its target (the flank walk). It kept doing that when the target was the hunters' search point, so hunters walked past the spot where the hero was last seen. Three similar problems had the same root: the camp flank (a search point never moves, so it always looks like a camping hero), taking cover from an empty spot, and the flanker/sniper/walker stand-offs. - Fix: new flag Drone.searching. A searching hunter now walks straight to the spot (operative.gd, specialist.gd). W130CI_OLD=1 restores the old behaviour. With the fix, the hunters headed more toward the spot than toward the hero in every local run that had samples (10 of 10). - Test cause: in part B the hero runs straight away from hunters on the same street, so from the hunters the spot and the hero are 0 to 5 degrees apart. The test only counts a sample when they are more than 25 degrees apart, so 4 of 13 local runs had 0 samples and failed with nothing measured. - Test change: I moved the check, with the same wording and threshold, into test_hunters_w130_d. That file's corner scenario is built for this check. It passes 4 of 4 locally (1.00 vs 0.84-0.86, 43-55 samples) and fails with W130H_OLD=1. Part B still prints its street figures. You should know this takes the check out of part B; the reason is that part B often has nothing to measure. Round 2 (CI 46231861528 on fcd9b77): shard 1 failed. - Test: test_energy_destructive_scene, checks "a real car is parked in the street for the fire" and "the burning field damages a real car standing in it", failed on both attempts. In round 1 the same test had already failed once and passed on its retry. - Cause: VehicleManager._release_farthest freed the farthest vehicle even when that vehicle doesn't count toward the car limit. Here it was the wave 130 hunters' police helicopter. Freeing it lowered the limit by one as well, so the list stayed full and spawn_parked returned null. A probe reproduced it (cap 6, then 5, list still 5). - Fix: _release_farthest now skips vehicles outside the limit (new outside_cap(), the same rule _count_fixed uses) and vehicles held for a mission. Without the second part, test_tankmis_w129 lost its provided tank once. W130CI_OLD=1 restores the old behaviour. - Checked afterwards:...

## Last notes of the agent

- 05:45:09 Now the edits.
- 05:45:58 Parse is fine (autoloads aren't loaded in check-only). Rerunning the probes.
- 06:04:11 Writing notes now.
- 06:51:33 Now notes, commit, push.
- 07:27:37 Green. Starting the APK build and collecting the flaky list for round 3.
- 07:37:45 Last step: add the green result to the notes and push it as a docs-only commit.

## Recent steps (last 40)

- 06:04:40 Find new CI run id
- 06:04:45 Wait for CI run to finish or fail
- 06:04:49 Block up to ~10 min for CI result
- 06:04:51 Block up to ~10 min more for CI result
- 06:04:53 Block up to ~10 min more for CI result
- 06:33:58 Read shard 1 failure
- 06:34:07 Compare test in previous run and context
- 06:34:13 Read failing fire car check
- 06:34:17 Read spawn_parked and _release_farthest
- 06:34:20 Read cap and _release
- 06:34:30 Find callers and reproduce locally
- 06:35:10 Read streaming release code
- 06:35:19 Probe vehicle list state before the napalm car
- 06:36:03 Read _count_fixed
- 06:36:13 Make _release_farthest skip out-of-cap vehicles
- 06:36:22 Rerun probe with fix
- 06:37:05 Run vehicle-related tests three at a time
- 06:46:08 Rerun the two failures new vs old
- 06:47:36 Locate tank_battle provided vehicle code
- 06:47:40 Read how the mission provides the tank
- 06:47:44 Compare bot output and find vehicle spawn path
- 06:47:54 Read provided vehicle spawn and shop fronts release
- 06:48:03 Also skip held vehicles and rerun failing tests
- 06:49:15 Compare tankmis new vs old twice
- 06:50:47 Run anim_w128 alone
- 06:51:47 Notes, commit round 2, push
- 06:51:54 Check round 2 run final status
- 06:51:59 List flaky tests in both runs
- 06:52:15 Find round 3 CI run id
- 06:52:20 Wait for round 3 CI
- 06:52:24 Get first-attempt failure messages of flaky tests
- 06:52:39 Block up to ~10 min for round 3 CI
- 06:52:41 Block up to ~10 min more for round 3 CI
- 06:52:43 Block up to ~10 min more for round 3 CI
- 06:52:45 Block up to ~10 min more for round 3 CI
- 07:27:39 Trigger Android build and list round 3 flakies
- 07:27:51 Wait for Android build to finish
- 07:37:43 Read APK artifact
- 07:37:52 Record green result and push docs commit
- 07:38:11 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
