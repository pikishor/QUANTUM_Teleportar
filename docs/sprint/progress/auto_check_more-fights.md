# check:more-fights (done)

agent id a7343c1793498f305, 70 events, first activity 2026-12-17T22:31:18.938Z, last activity 2026-12-21T06:24:02.954Z

## Final report

Checker result for wave 146 more-fights: the builder's five fixes hold, with one correction. The colossus check did not fail reliably on the old code, so I added a deterministic check and committed it. Worktree: /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_20ff7b92-c62-3 Branch: worktree-wf_20ff7b92-c62-3 Head: b532d4c0 (builder's 218685fb, then checker commits 01b3c5b4 and b532d4c0) All runs were headless under `flock /tmp/w137_godot.lock`. | Test | New code | Old code (switch) | |---|---|---| | `test_w146_landed.gd` | PASS | FAIL L1 (`W146L_OLD=1`) | | `test_w146_boss_soft.gd` | PASS: smelter -39 % and -41 %, colossus -45 % and -46 % over two runs, both still standing | FAIL, but see the correction below (`W146B_OLD=1`) | | `test_w146_firestorm_hurl.gd` | PASS | FAIL U1..U5 (`W146F_OLD=1`) | | `test_w146_vehicle_hud.gd` | PASS 26 of 26 | FAIL V2 and V4 for gunship and tank (`W146V_OLD=1`) | | `test_w146_more_jobs.gd` (run directly, `--timeout=900`) | PASS J1..J9 | FAIL J7 (`W146F_OLD=1 J_PARTS=fire`) | The more-jobs run gave: HIJACK 347 m driven, pays 500; HELI RESCUE 4 of 4 steps, 3 landings, pays 1429; FIRESTORM 3 of 3 steps, pays 740 (the builder reported 840); 0 step fails, 0 deaths. **Correction (fixed in 01b3c5b4):** - **Problem:** on my first old-code run the colossus lost 34 % against the 33 % bar, so S2 passed and only the smelter check S1 failed. A second old-code run gave 26 %. The 12 s fight depends on how many aim passes hit. - **Fix:** I added check S5 to `test_w146_boss_soft.gd`. It feeds 60 rounds of 40 straight into the smelter plate and the colossus hull, with no aim and no clock. - **Result:** on new code the smelter overheats and the hull lets through at least 1.4 times the sealed amount. On old code there are 0 overheats and exactly the sealed 1080, so S5 fails. - No bar was lowered and no check was removed. **Diff review:** the game-code changes (`verb_boss.gd`, `roster_boss.gd`, `hero_verbs.gd`, `firestorm_steps.gd`, `world_steps.gd`, `touch_controls.gd`) are additive, remove nothing, and each sits behind its own `W146*_OLD` switch. I found no game-code defects. **Not re-run by me:** the perf gate, the rendered frames, and the builder's regression list. I changed one test file and no game code. The builder's figures stand unverified: LOW total draws 96 of 100 (one above the 95 baseline in the task, under the limit) and MED triangles 274k of 280k. The `test_w144_boss_amp` skimmer flake (14 % against a 15 % bar on one run in four) is also as the builder reported; I did not re-run it. The checker section is appended to `docs/sprint/progress/w146-more-fights.md`. Temp logs are deleted and the worktree is clean.

## Last notes of the agent

- (none)

## Recent steps (last 40)

- 06:10:06 Show worktree state, recent commits and diff summary
- 06:10:09 Read the game-code diff, progress log and test runner
- 06:10:11 Read the rest of the saved diff
- 06:10:15 Find how tests are run and what the log says
- 06:10:22 Run four new tests on new and old behaviour under the shared lock
- 06:10:23 Read the boss and landed tests
- 06:10:26 Check how airborne is set and the old-mode switches in tests
- 06:10:30 Find callers of landed and check test progress
- 06:14:33 Wait and summarise test logs
- 06:18:01 Read colossus damage and crack code
- 06:18:16 Add a deterministic boss check and rerun new and old
- 06:20:13 Commit the test fix, then run the long jobs test on new and old
- 06:20:14 Check the jobs test for set-up shortcuts
- 06:20:20 Wait for the jobs runs and show results
- 06:23:51 Append checker section, commit, delete temp logs
- 06:24:02 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
