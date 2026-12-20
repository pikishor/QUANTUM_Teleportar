# w145-missions progress (score_w144 gap 2: Missions 6, Store 5)

Branch `worktree-wf_3716f4f9-f2f-2`, based on origin/main e28a7645. Resumed after a usage limit: the first attempt's work (commit 86d6aadb) was kept and continued, nothing redone.

## What was added (nothing removed, city / map / job list untouched)
- **A new kind of job: FIRESTORM** (`scripts/missions/quantum_jobs.gd`, `scripts/missions/firestorm_steps.gd`). Reach the Vael fuel dump, torch its fuel trucks (a truck counts the moment it burns; fire carries from one to the next), fight the guards, get clear, and the whole dump goes up in one pooled quantum blast with a chain of cook-offs. It sits on top of the sixteen city types and the world / air / tank / snake missions. It uses pooled vehicles, pooled enemies and table blasts only (no new nodes). `W145J_OLD=1` gives the old board.
- The board offers FIRESTORM for sure after the first finished job, then now and then. It never takes a card promised by the place the hero stands at.
- **Probe phase `mission`** (`tests/w145_mission_lib.gd`, `C_PHASES=mission` in `tests/dev_w136_critic.gd`): two whole board jobs fought through by real fingers, nothing finished by set-up, no god mode.
- **Fresh-profile first hour by touch** (`tests/test_w145_first_hour.gd`): the live game (not the test flow) from the title to the goals list.

## What blocked the first hour, and the fix
| Blocker | Fix | Test that fails on old code |
|---|---|---|
| FIRST LAUNCH graphics notice was drawn across the title's emblem and plate | `auto_quality.gd`: at the foot of the screen while on the title | first_hour H1b |
| Phone HUD polled GRAB before the Player's first tick: script error on every boot | `hero_verbs.gd` find_target guards a missing player | firestorm F9 |
| The '?' / '!' alert pip over a guard was drawn as a filled white bar plate | `fx_threat.gdshader`: health-bar branch is mode 3 only | firestorm F10 |
| A job's own outcome line could not be shown on the result card | `mission_board.gd` reads the offer's `outcome` first | firestorm F7, mission_touch M8 |
| No new kind of job for 9 waves; no job played to its end by finger | FIRESTORM + probe phase | mission_touch M5-M8, first_hour H6-H7 |

## Results (this build)
- `test_w145_firestorm.gd` headless: PASS.
- `test_w145_mission_touch.gd` headless: PASS. Rendered (xvfb 844x390, Vulkan Mobile, LOW, C_FPS=7): PASS, 9 of 9. KILL PATROL: 2 of 2 steps by play, 3 enemies dropped, 154 shots, 200 m by the stick, 450 credits. FIRESTORM: 3 of 3 steps, 3 trucks torched, 23 enemies dropped, 709 shots, 221 m, dump blew once with the hero 42 m away, paid 402 = offer 365 + 10 % streak, card "STREAK x2", deaths 0, step fails 0. 0 "material is null" errors.
- `test_w145_first_hour.gd` headless: PASS, 13 of 13. Rendered: PASS, 13 of 13. Title with PLAY, prologue, LANDFALL (training) by finger, result card, board, FIRESTORM by finger, STREAK x2 card, FREE ROAM, map, GOALS (3 of 8 done by play), GPS route, autosave (CONTINUE next launch), deaths 0, step fails 0.
- Frames: `docs/sprint/progress/w145-missions/` (`c136_LOW_m1_*`, `m2_*` for the two jobs; `fh_*`, `fh1_*`, `fh2_*` for the first hour).

- Perf gate `PERF_CHECK=1 tools/perf_report.sh 0 1 2`: exit 0, all OK. LOW total draws 98 / 100 (triangles 148 006), MED 125 draws, triangles 278 153 / 280 000, HIGH 143 draws, 387 592 triangles. Airfield views PASS on all three tiers. No limit was raised. FIRESTORM is not in the staged view (it runs only while its job is active, on pooled vehicles, enemies and blasts).

## Honest limits
- LOW total draws read 98 here against the 95 quoted for main; still under 100, but the 3 draws were not traced to a cause (the board's offers differ now, so the offer beacons in view can differ).
- The "first hour" run is the first-hour flow (title, training, first job, second job, goals), about 4 minutes of wall time, not sixty minutes of play.
- The rendered first-hour run prints 20 "Parameter material is null" lines, all after the last check, while the scene is freed at the end of the test (the known free-time error from W144; it belongs to the wider-checks area). None during play.
- Rendered runs were LOW only. Audio was not heard.
- One fix in the resumed session was to the test itself: H1b compared canvas units against 390 screen pixels; it now compares against the canvas height. It still fails on the old notice position.

## Resume check (second resume)
- Re-ran headless on commit 458252a2: test_w145_firestorm, test_w145_mission_touch, test_w145_first_hour all RESULT PASS, 0 script errors. Neighbours test_mission_board, test_hero_verbs, test_new_verbs, test_onboarding PASS. Rendered runs and the perf gate were not repeated in this resume; their numbers above are from the earlier session.

## Checker (wave 145, missions)
Reviewed the diff e28a7645..28366b2d (production: fx_threat.gdshader, auto_quality.gd, campaign_runner.gd, firestorm_steps.gd, quantum_jobs.gd, mission_board.gd, hero_verbs.gd, mission_board_screen.gd, vehicle_manager.gd; tests: dev_w136_critic.gd, w145_mission_lib.gd and the three w145 tests). Nothing was removed. The only change to an existing behaviour outside the new job is `mission_board._end`, which now reads the offer's `outcome` first. No older builder sets that key, so the old jobs still show their OUTCOMES line (M3 shows KILL PATROL's).

All runs were headless, under `flock /tmp/w137_godot.lock`, and each ran to its RESULT line:
| Run | Result |
|---|---|
| test_w145_firestorm (new code) | PASS 34/34, 0 script errors |
| test_w145_mission_touch (new code) | PASS 9/9, 0 script errors. KILL PATROL: 2/2 steps, 5 kills, 65 shots, 231 m. FIRESTORM: 3/3 steps, 3 trucks, 9 kills, 180 shots, dump blew once at 42 m, paid 402 = 365 + 10 %, STREAK x2. Deaths 0 |
| test_w145_first_hour (new code) | PASS 13/13, 0 script errors, 71 s wall |
| firestorm with old hero_verbs.gd, old fx_threat.gdshader and the old `_end` outcome line | FAIL: F10 and F7 fail as claimed. **F9 PASSED on old code**: see the fix below |
| first_hour with old auto_quality.gd | FAIL: H1b only (notice at y 92 to 147, across the title) |
| mission_touch with `W145J_OLD=1` (no quantum job) | FAIL: M5, M6, M7, M8 |
| firestorm with only old hero_verbs.gd, after the fix | FAIL: F9 only ("1 engine errors") |
| firestorm on new code, after the fix | PASS 34/34 |

**What was wrong, and the fix (commit cc23d83b):** F9 claimed "[old fails]" but passed on old code. In the old `HeroVerbs.find_target` the script error still returns the typed default `{}`, so the check "answers {}" was true either way. F9 now also counts engine errors through `OS.add_logger` (the same method test_w144_stability uses) and requires 0. It now fails on old code and passes on new code. No check was made weaker and no limit was raised.

Notes:
- The result card's "+963 CREDITS" in frame m2_card_streak is not the job's pay. It is everything earned during the job (MissionRewards.complete: kill bounties plus the 150 mission bonus plus the job's 402). This is existing behaviour, not a bug from this wave.
- Not repeated by the checker: the rendered xvfb runs, the frames and the perf gate. Their figures above are the builder's. The open items stand: LOW draws 98/100 not traced, "material is null" at quit, no rendered MED/HIGH runs, audio not heard.
