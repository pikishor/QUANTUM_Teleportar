# w135-ci-apk (done)

agent id a96c2baf844d79134, 132 events, first activity 2026-12-01T23:24:53.544Z, last activity 2026-12-02T01:01:13.612Z

## Final report

GREEN 482869d6 APK https://github.com/pikishor/QUANTUM_Teleportar/actions/runs/46781898667 ARTIFACT 15557039697 325359472 The Android build passed. The artifact is android-debug-apk, 325359472 bytes, not expired. **What was red:** CI run 46769474725 on 4739ede6 failed in one place: shard 1, `test_shooting_accuracy`, which failed on both attempts with a different check each time. - **Attempt 1:** "zero-spread hitscan on a stationary target: 99.4 % (177 / 178)". The one miss hit `PropColliders/PropCollider18` 27.1 m out: the muzzle line was blocked while the camera line was clear. - **Attempt 2:** "a grenade or launcher round lands where the crosshair is ... over 2 throws", because both 25 m throws were skipped since the camera line was not clear. It also failed "lower on the body it is a highlight" with an empty zone. **Cause:** the test, not a wave 135 game regression. `_find_spots` checks its shooting lines with rays cast from far away, at chest height. Street props only get colliders within 38 m of the hero (the `CityColliders` pool follows him). So a knee-high bench or bollard on the lane could not be seen when the spot was picked, and was solid once the hero stood on the spot. The throws (aimed at the ground) and the legs frame (0.6 m high) all run from spot 0, below the chest-height ray. I reproduced it with a probe that stands the hero on each spot: 5 of 70 spots had a PropCollider (once an OuterChunks chunk) cutting the throw or legs line, at 0.2 to 1.3 m high. **Fix** (test only, same checks and thresholds; commit 482869d6, file /home/user/QUANTUM_Teleportar/godot/tests/test_shooting_accuracy.gd): - `_lane_clear` checks the lane at 1.5, 0.9 and 0.35 m, both in the centre and 0.8 m to the right. - `_confirm_spots` checks every picked spot again with the hero standing on it and drops any spot a prop cuts. 10 to 13 of 14 spots are kept; the test needs 6. After the fix the probe found 0 of 61 spots blocked, and the test passed 6 of 6 locally (3 runs at a time, with the DejaVu fonts.conf). **Second CI run:** 46776241869 on 482869d6 passed, and android.yml then passed. **Tests that only passed on a retry (not touched):** - Run 1: - `test_tankmis_w129`: ENTER back into the tank. - `test_hunters_w130_d`: 0 lost-search samples. - `test_interior_gameplay`: node leak 3768 -> 3784. - `test_reach_w120`: one drop 0.9 m under the ground. - `test_melee_gadgets`: the decoy lands. - `test_tankmis_w129_b`: tank_convoy took 267 s against a 260 s budget. - Run 2: - `test_w129_critic`: the hero was made WANTED in the tank battle, with 1 police car chasing. - `test_vehicle_overlap`: on the north highway two hulls overlapped for 23.94 s. - `test_full_quick`: node leak 5111 -> 5530, limit 5519.9. - `test_w128_open`: sport, "ENTER did not board". **Notes:** - /home/user/QUANTUM_Teleportar/docs/sprint/progress/w135-ci-apk.md - the "Wave 135 CI fixes" section at the end of /home/user/QUANTUM_Teleportar/docs/HANDOFF.md

## Last notes of the agent

- 00:04:52 Now 0 of 61. Run the real test several times under load.

## Recent steps (last 40)

- 23:25:00 Verify run status query and read CI notes
- 23:25:03 Wait up to 10 minutes for CI result
- 23:34:46 Wait up to 10 minutes for CI result
- 23:44:29 Wait more and show job states
- 23:54:12 Wait more and show job states
- 23:59:36 Read annotations of Godot shard jobs
- 23:59:42 Locate failing test and its checks
- 23:59:45 Read the two failing check sections
- 23:59:51 Find font trick and fetch shard 1 log
- 23:59:54 Show non-ok lines of both attempts
- 23:59:59 Read test setup and wave 135 file list
- 00:00:01 List code files changed in wave 135
- 00:00:03 Read new near traffic and related diffs
- 00:00:09 Run shooting accuracy test 3 times in parallel
- 00:01:45 Show local miss and matrix logic
- 00:01:47 Read spot finding, matrix and line checks
- 00:01:55 Show wave 135 camera and weapon diffs
- 00:02:00 Check history of this test in older logs and handoff
- 00:02:20 Look at road point picker and prop colliders
- 00:02:35 Probe low line blockers across many spots
- 00:03:19 Require low lanes clear when picking spots
- 00:03:25 Re-run probe with the stricter spot picker
- 00:03:54 Read prop collider streaming
- 00:04:00 Check collider pool reach and follow caller
- 00:04:11 Add spot confirmation with hero standing on spot
- 00:04:19 Probe again with confirmed spots
- 00:04:55 Run fixed test 6 times, 3 in parallel
- 00:08:09 Check tree state and trailers
- 00:08:26 Write notes, commit fix and push
- 00:08:30 Find the new CI run
- 00:08:54 Wait in background for new CI run
- 00:08:56 Wait up to 10 minutes for CI result
- 00:08:58 Wait up to 10 minutes for CI result
- 00:09:00 Wait up to 10 minutes for CI result
- 00:38:03 Wait up to 10 minutes for CI result
- 00:47:37 Read flaky annotations and start the APK build
- 00:48:00 Wait for Android build and list artifacts
- 00:58:03 Wait for Android build result
- 00:58:22 Wait more for Android build and list artifacts
- 01:01:13 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
