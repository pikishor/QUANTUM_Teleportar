# build:world-hero (done)

agent id adae4afdf64ecd3a1, 523 events, first activity 2026-12-17T21:25:02.929Z, last activity 2026-12-20T19:09:19.980Z

## Final report

w146-world-hero is finished. I added a second set-piece type, cafe terraces with people sitting at them, and a smoother aim and run blend on the hero. The cost is paid by drawing only the door markers near the camera, and the perf gate passes on all tiers. The CC0 model pass on the hero, cars and civilians was not done. - Worktree: /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_20ff7b92-c62-1 - Branch: worktree-wf_20ff7b92-c62-1 (base origin/main b781000f) - Commit: 47c59f12441018743fc4f9fb11a809b0cdf396f3 - Progress log: docs/sprint/progress/w146-world-hero.md - Frames: docs/sprint/progress/w146-world-hero/ (844x390, HUD off, LOW and HIGH; `before_*` / `after_*` and `cmp_*` sheets with before on top) Nothing was removed or shrunk. Each change has an `*_OLD=1` switch so a scorer can render or test the wave 145 version. | Gap (score_w145 gap 1) | Status | Proof | |---|---|---| | Second district or set-piece type | FIXED | LANTERN ROW (`godot/scripts/world/city_lantern_row.gd`): 14 night-market streets with 450 glowing lanterns, bunting and NIGHT MARKET banners hung between buildings 5 to 7.5 m over the road. The market street by the spawn and the avenue x = 0 of the walk frames always get one. It adds no node and no draw call (it rides in the street-detail mesh). Full detail within 56 m, a lighter version to 190 m. `tests/test_w146_lantern_row.gd` L1–L4 PASS; with `W146L_OLD=1 W146T_OLD=1` it fails 9 of 14 checks. | | Denser sidewalk life | FIXED | New street kind TERRACE: 356 cafe sets (table, two chairs, parasol) on the wide core sidewalks. None is on the walkers' line or in front of a door, and the tables are solid. `godot/scripts/ambient/terrace_life.gd` seats people from the existing crowd pool (LOW 4, MED 6, HIGH 8 at once). T1 and T2 pass; `cmp_high_terrace_noon.jpg` shows two people at a table where the sidewalk was bare. | | Smoother gait | FIXED (aim and run blend only) | In `hero_anim_tree.gd` the aim stance and run lean now ease in and out instead of snapping in one frame. `tests/test_w146_gait_glide.gd` (real touch: FIRE, stick, JUMP) passes 7/7. With `W146G_OLD=1` it fails: crouch moved 6.0 cm in one frame (now 0.8 cm), run weight 1.00 per frame (now 0.10), chest lean 0.200 rad per frame (now 0.019). The leg cycle itself is unchanged. | | Pay for it within the perf gate | FIXED | The door-marker MultiMesh drew all 2130 doors every frame. It now draws only doors within 300 m of the camera (162 at the spawn), which frees about 12k triangles on MED. `tests/test_w146_door_window.gd` passes 6/6; with `W146D_OLD=1` it fails. Without this window the same build measured MED 285.7k (over). | | Perf gate `PERF_CHECK=1 tools/perf_report.sh 0 1 2` | PASS, exit 0 | LOW 98 total draws / 149.6k (wave 145: 98 / 150.2k). MED 125 / 274.0k of 280k (my old-switch run: 274.5k). HIGH 143 / 378.3k. Airfield views pass on all three tiers. LOW is 98 draws, not the 95 the task quotes; it is the same as before this change. | | Frames at LOW and HIGH, be...

## Last notes of the agent

- 15:27:20 Meanwhile, read the street detail and props systems.
- 15:32:34 Now let me write the LANTERN ROW set-piece module.
- 15:33:30 Fix the pennant to use vertex/tri with winding correction.
- 15:36:35 Run the gait test new and old (under lock).
- 15:50:24 Now the world test for lanterns and terraces.
- 17:51:21 Now the progress log.

## Recent steps (last 40)

- 17:05:48 Commit and wait for frames
- 17:10:53 List rendered frames
- 17:14:58 Wait for before frames
- 17:24:54 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/wh/frames/before_low_terrace_noon.png
- 17:25:04 Print terrace spot from new build terrace view
- 17:26:30 Fix old-city terrace view spot to match new
- 17:26:33 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/wh/frames/after_low_terrace_noon.png
- 17:26:42 Re-render after frames and before terrace/aim views
- 17:26:47 Check PIL and contact sheet tool
- 17:26:54 Find node limit test and regression candidates
- 17:27:05 Run regression batch of related existing tests
- 17:27:09 Check 7000 limits in tests
- 17:27:18 Check re-render and regression progress
- 17:37:18 Build before/after comparison sheets
- 17:37:20 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/wh/frames/cmp_high_market_dusk.jpg
- 17:37:21 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/wh/frames/cmp_low_avenue_noon.jpg
- 17:37:25 /tmp/claude-0/-home-user-QUANTUM-Teleportar/2e2fe9d5-4efc-51be-91b4-8eed795e3168/scratchpad/wh/frames/cmp_high_street_noon.jpg
- 17:37:28 Check second render chain and regression
- 17:44:12 Wait on renders and regression
- 17:51:16 See which Godot runs hold the machine
- 17:51:20 Extract perf numbers for the log
- 17:51:46 /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_20ff7b92-c62-1/docs/sprint/progress/w146-world-hero.md
- 17:51:51 Save frames as jpg into docs and commit
- 17:51:55 Wait for lock-bound runs
- 18:01:51 Rerun before terrace/aim frames then regression batch
- 18:01:55 Wait on lock-bound chain
- 18:11:58 Update before frames and add more comparison sheets
- 18:12:00 /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_20ff7b92-c62-1/docs/sprint/progress/w146-world-hero/cmp_high_terrace_noon.jpg
- 18:12:04 Commit updated comparison frames
- 18:12:06 Wait on regression batch
- 18:21:59 Continue waiting on regression
- 18:32:00 Check slice life test on old switches and rerun new
- 18:32:01 Read the failing slice life check
- 18:32:05 Wait for regression and slice check
- 18:42:03 See who holds the lock now
- 18:42:09 Wait on remaining checks
- 18:52:10 Wait on remaining checks
- 19:02:13 Wait for new slice result
- 19:09:03 Finalize log, commit, clean temp files
- 19:09:19 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- .claude/worktrees/wf_20ff7b92-c62-1/godot/scripts/world/city_lantern_row.gd
- .claude/worktrees/wf_20ff7b92-c62-1/godot/scripts/ambient/terrace_life.gd
- .claude/worktrees/wf_20ff7b92-c62-1/godot/tests/test_w146_gait_glide.gd
- .claude/worktrees/wf_20ff7b92-c62-1/godot/tests/test_w146_lantern_row.gd
- .claude/worktrees/wf_20ff7b92-c62-1/docs/sprint/progress/w146-world-hero.md
