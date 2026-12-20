# build:visuals-world (done)

agent id a4858f68ab5d6b948, 395 events, first activity 2026-12-16T14:44:20.356Z, last activity 2026-12-16T18:23:06.494Z

## Final report

I made one real lighting change that makes the city look less like a toy box, but I did not do most of the rest of the task: no new PBR textures, props, building variety or LOD/impostor work. Neither Visuals nor World is likely to reach 8/10 from this alone. **Why the city looked like a toy box:** LOW has no sun shadows at all, and MED's shadows stop at 55 m. So every street, wall, car and bench was lit evenly at every hour. **What I added:** building shadows on every tier, at no cost in draw calls or triangles. - At load, the game builds a small height map of every roof (`scripts/world/city_sun_shadow.gd`, 2 m per pixel, 1.2 MB). - The ground, building, street-furniture and traffic-car shaders read it to decide what is in a building's shadow (`assets/shaders/city_sun_shadow.gdshaderinc`). - Sunlit surfaces get a warm tint and shaded ones a cool tint. - The lower floors of narrow streets and the street floor between tall blocks are darker, and walls get a dark line where they meet the pavement. - The day/night code drives the sun direction: full shadows by day, none at night, weak when overcast. - On LOW the shadows cover the whole view. On MED and HIGH the real shadows keep the near field and these take over beyond 55 m and 130 m. LOW+ has them off. - `W143V_OLD=1` gives the wave 142 look. It shows most clearly in the 16:00 frames: whole streets in a tower's shade, and diagonal shadow bands across the towers. At noon the sun points straight down the north–south streets, so those shadows are short and less visible. Night is unchanged except for the darker lower floors. The hero and the player-driven vehicles do not pick up these shadows, so they can look lit while standing in shade. The GPU cost is 7 to 15 extra lookups per pixel of a tiny texture. The perf gate does not measure GPU time, so that cost is not measured. **Proof** - **New test** `godot/tests/test_w143_visuals.gd`: passes 26 of 26 on the new code and fails 9 of 26 with `W143V_OLD=1`. It checks the roof heights, the settings on each tier, the sun value, shade behind 30 tall towers at 16:30, the furniture and traffic-car materials, and the darker lower floors. - **Existing tests:** 16 related tests all pass (test_w140_visuals, test_day_night, test_lighting_polish, test_materials_v2, test_quantum_materials, test_visual_fixes2, test_post_fx2, test_world_look_w136, test_traffic_density, test_signage, test_wear_layers, test_world, test_atmosphere, test_city_kit, test_big_city, test_cars_v2). - **Frames:** 36 before/after pictures at 844x390 on LOW and MED, in `docs/sprint/progress/w143-visuals-world/`. They show 9 fixed views (noon, dusk, night and 16:00 street, avenue and block shots), with the HUD off and the weather held clear. "Before" uses `W143V_OLD=1`. To re-capture: `godot/tools/w143_city_look.sh TAG QUALITY OUTDIR`. - **Perf gate:** all tiers OK. | Tier | Draws | Triangles | Texture memory | |---|---|---|---| | LOW | 94 / 100 | 138k / 160k | 124 MB | | MED | 125 / 140 | 279.1k ...

## Last notes of the agent

- 16:49:37 Now wire props and near traffic.
- 17:20:24 Meanwhile I'll draft the progress log.
- 17:57:05 Now run the HIGH air perf check once tests finish.
- 18:22:38 Everything passed. Now I'll update the log with the results, commit, and clean up the temp files.

## Recent steps (last 40)

- 17:16:18 Check running Godot processes and load
- 17:16:23 Check air perf output
- 17:20:25 Check air perf output
- 17:25:07 Check air perf output
- 17:30:01 Run w143 test
- 17:30:48 Fix canyon uniform; run test new and old
- 17:32:18 Relax canyon threshold and debug
- 17:33:09 Rerun with similar-height selection
- 17:33:37 Rerun test
- 17:34:07 Capture final before/after frames LOW and MED
- 17:34:10 Find tests touching changed code
- 17:34:11 Check why final capture finished fast
- 17:34:13 Inspect scratchpad contents
- 17:34:21 Add capture tool and run final before/after frames
- 17:34:27 Run related existing tests
- 17:34:30 Check shop front material copying
- 17:34:32 Check frame capture progress
- 17:38:34 Check progress
- 17:43:18 Build before/after pairs
- 17:43:20 /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_93341b75-780-3/w143look/pair_low_avenue_pm.png
- 17:43:20 /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_93341b75-780-3/w143look/pair_low_street_pm.png
- 17:43:31 Check progress
- 17:48:04 Check progress
- 17:52:59 Convert frames to jpg in docs and measure contrast
- 17:53:04 Build MED pairs
- 17:53:05 /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_93341b75-780-3/w143look/pair_med_block_pm.png
- 17:53:06 /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_93341b75-780-3/w143look/pair_med_avenue_pm.png
- 17:53:33 /home/user/QUANTUM_Teleportar/.claude/worktrees/wf_93341b75-780-3/docs/sprint/progress/w143-visuals-world.md
- 17:53:34 Check test progress
- 17:56:56 Show changes
- 17:57:03 Commit the work
- 17:57:05 Check test progress
- 18:01:08 Run HIGH airfield perf views
- 18:01:10 Check remaining tests and air perf
- 18:06:02 Check progress
- 18:11:01 Check results
- 18:13:04 Check results
- 18:17:46 Check results
- 18:22:43 Finalize log, commit, clean temp files
- 18:23:06 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- .claude/worktrees/wf_93341b75-780-3/docs/sprint/progress/w143-visuals-world.md
