# Wave 146 score (main 77cf1565)

Scorer: independent reviewer, touch only. Method and strictness as in `docs/sprint/score_w145.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile.

## How it was played, and what was NOT
- Existing worktree, `godot --import` rerun (clean, 17 s). Vulkan Mobile on lavapipe under `xvfb-run -s "-screen 0 844x390x24"` at 844x390 for rendered runs; every Godot run under `flock /tmp/w137_godot.lock`. Frames and logs in `docs/sprint/score_w146/` (city, hud, logs, wide). Audio is not heard by a person (dummy driver); the Master bus is recorded to a real wav instead (`wide/mix/mix.wav`).
- **Run 1, city frames** (`tools/w146_world_hero.sh`, HUD off, 30 fps fixed): LOW and MED, 8 views each (street noon / dusk, avenue noon, market noon / dusk, terrace noon, run, aim + fire). 16 of 16 saved. `city/`. (Same bot the builder used, so it is the same camera spots, not new ones.)
- **Run 2, 14 W146 tests headless** (new code only, one at a time): lantern_row 15 ok, gait_glide 7/7, door_window 8/8, boss_soft 10/10, firestorm_hurl 7/7, vehicle_hud 26/26, audio_variety 14/14, more_jobs 9/9 (HIJACK, HELI RESCUE, FIRESTORM), landed 5/5, hull_hit 5/5, pinch 5/5, store 9/9, finger_drive PASS. 0 SCRIPT ERROR lines in all. **test_w146_enter_room failed once** (E6, "no car goes over the cap": 2 vehicles before and after, wanted fewer) and then passed on 2 reruns; this is the cap-recount timing the last CI rounds were fixing, so a flake, but seen. `logs/`.
- **Run 3, rendered HUD and verb frames** (`test_w146_vehicle_hud`, `test_w146_firestorm_hurl`, PASS with `--timeout=500`; with the default 140 s they time out on lavapipe): gunship and tank base / tray, GRAB / lift / throw / impact / burning. `hud/`.
- **Run 4, wide checks** (`tools/w145_wide_checks.sh`, `wide/summary.txt`): drive PASS (sedan 40 s, 250 m, top 22 m/s, orphans 0), fly PASS (city / mountain / river, 9 h and 18 h, 686 s wall, orphans 0), audit 6/6 PASS (touch audit, menus, screens, W137 layout, W144 goals, W145 wide), mix PASS (M1..M7), MED critic probe PASS (79 foes: 69 dropped, 10 alive, all 10 bosses lost hp). Every step: 0 script errors, 0 "material is null", 0 "leaked at exit", 0 "still in use", orphans 0.
- **Not re-run by me (builder's proof, read only)**: the 60-minute first hour (`progress/w146-audio-store/hour/hour_summary.txt`: PASS, 60.5 game min, 11 jobs of 6 kinds, 4879 m driven, 0 deaths, memory x1.09, no frames), the perf gate (given: LOW 95/100 draws, MED 273,807/280,000 tris, HIGH 143 draws), the low-end gate, full CI, HIGH quality probe, flick / multi-touch beyond the audit, heat rides, a fly or drive judged from video, audio heard by a human, music judged for taste. Not done by anybody: story chapter 2 by finger, tablet / Apple store sets.

## Does the game feel amped?
Yes, more in the world than in the fights, and the world finally has a night.
- **LANTERN ROW and terraces: SEEN.** `city/w146_med_market_dusk.png`: paper lanterns and bunting strung over the road, neon SYNTH / NOODLE signs, haze, a crowd of tall people on the pavement, taxis and a van. `w146_med_terrace_noon.png`: a parasol table with two seated people under a QUANTA BAR sign. `w146_low_street_noon.png` / `med_street_noon`: strings over the avenue, a bus shelter, café neon. Clear step up from W145's flat day street. Still low-poly: people are boxy, cars the same models, avenue-from-afar (`low_avenue_noon`) barely shows the row.
- **Run / aim: partly seen.** `w146_low_run_a.png` shows the hero mid-stride with a lean; gait_glide PASS proves the aim stance and run lean ease in (0.2 s) instead of snapping. The leg cycle itself is unchanged; no video, so "smoother" is a number, not an impression.
- **Vehicle HUD: SEEN.** Tank frame (`hud/w146_vhud_tank_1_base.jpg`) has MORE, PAUSE, EXIT, COAX, SMOKE, BRAKE, FIRE (7 discs; 10 before); gunship 8 (was 10); tray brings every extra back, ARMS and VIEW take a finger. The heli / tank HUD gap from W145 is closed.
- **FIRESTORM verb: SEEN.** `hud/w146_hurl_*`: GRAB appears 9 m from a fuel truck, a held finger lifts it, release hurls it onto the next truck, 2 of 3 torched with 0 shots. Real new verb, one job.
- **More jobs by finger (headless)**: HIJACK AND DELIVER (348 m driven, 490 cr), HELI RESCUE (5458 m flown, 4 of 4 steps, 3 landings, 1429 cr), FIRESTORM 3 of 3 (135 shots, paid 849). Deaths 0, no god mode. No frames of these two.
- **Audio**: district beds (4 OGG loops, brightness spread 11.3 dB between districts), nine vehicle mixes, six different rides sound different on the Music bus (6 of 6), nothing clips (peak -6.3 dBFS); mix run: steps +3.2 dB over the score, blasts 17 dB over it, ducks to -28.9 dB under a blast, blast peak -1.0 dBFS, 17.2 s wav. Recorded, not heard.
- **Bosses (MED, 12 s)**: overseer -50 %, smelter -37 % (W145: -24), bulwark -28, hound -52, skimmer -46, phasewright -33, mech_colossus -57 (W145: -25), sea_leviathan -40, air_gunship -67, hive_warden -68. All 10 lose 28 to 68 %; the soft spots are gone, the new low is bulwark.

## Checks of the wave 146 changes
| Change | Evidence | Verdict |
|---|---|---|
| LANTERN ROW night-market streets | lantern_row 15 ok + market / street frames LOW + MED | PROVEN, SEEN |
| Cafe terraces, 254 terraces / 508 chairs, seated people | lantern_row T checks, terrace_noon frame (2 seated) | PROVEN, SEEN |
| Smoother run and aim | gait_glide 7/7 (real touch) + run frame | PROVEN (numbers; no video) |
| Door-marker window (pays the perf budget) | door_window 8/8 | PROVEN |
| District ambience, more variety, per-vehicle mix | audio_variety 14/14, mix PASS | PROVEN (recorded, not heard) |
| Softer boss pacing / smelter and colossus tuning | boss_soft 10/10; MED probe smelter -37, colossus -57 | PROVEN |
| More driving and air jobs | more_jobs J1..J9 (HIJACK, HELI RESCUE) | PROVEN (headless, no frames) |
| FIRESTORM hurl verb | firestorm_hurl 7/7, rendered PASS, 5 frames | PROVEN, SEEN |
| Heli and tank HUD tray | vehicle_hud 26/26, rendered frames | PROVEN, SEEN |
| Landed-heli, hull-hit, pinch, enter-room fixes | landed, hull_hit, pinch PASS; enter_room 1 fail then 2 pass | PROVEN (enter_room flaky once) |
| Play phone store art, 60-minute first hour, low-end gate | store 9/9 PASS; hour summary read | store PROVEN; hour and gate NOT re-run |
| Leaks at quit, material errors | 0 in drive, fly, audit, mix, MED | PROVEN gone in headless / probe runs; the rendered HUD / hurl tests still print ObjectDB leak + "resources still in use" at exit |

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | W142 | W143 | W144 | W145 | W146 | Change |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 5 | 6 | 7 | +1 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 4 | 4 | 6 | 6 | 6 | 0 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 7 | 7 | 0 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 7 | 7 | 7 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 7 | 7 | 7 | 7 | 0 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 7 | +1 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | 7 | 7 | 0 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | 7 | +1 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 7 | 8 | 8 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **5.1** | **5.4** | **5.9** | **6.6** | **6.9** | **+0.3** |

## Notes per area
- **Visuals 7 (+1)**: the night-market dusk frame reads as a place (lanterns, bunting, neon, haze, people, parasols). Not 8: hero, cars and civilians are the same low-poly models (the CC0 model pass was not done), the lanterns are far less visible from the avenue, HIGH was not judged by me.
- **Animation / feel 6**: the aim / run weights glide now, but the leg cycle is unchanged and I only have stills and numbers; the hero is still stiff in the frames and the civilians are static boxes.
- **Controls 7**: heli and tank HUDs are down to 7 to 8 discs with a working tray; on-foot HUD unchanged. Not 8: no flick or multi-touch run, tray folds only on a timer, still 8 discs in a plane / heli.
- **Combat 7**: all 10 bosses are now fightable (28 to 68 %), smelter and colossus fixed. Not 8: no new weapon or enemy behaviour; still the shoot-and-run loop; the only new verb (hurl) is one job.
- **Vehicles 7**: a car, a heli rescue and flights work by finger and the tray helps, but handling, models and damage feel did not change; HIJACK and HELI RESCUE have no frames from me.
- **World 7 (+1)**: second set-piece type (14 night-market rows), 254 terraces with seated people, ambience per district. Not 8: same four districts, props and people still sparse and boxy, the rows are only near the spawn / in the core.
- **Missions 7**: 4 of 17 job kinds played through by finger in my runs (HIJACK, HELI RESCUE, FIRESTORM plus the earlier ones in the builder's hour: 6 kinds), FIRESTORM has its own verb, paid and fair. Not 8: story chapter 2 (BORROWED WHEELS) still not finished by finger in an hour, most job kinds never played, jobs reuse the same street.
- **Audio 7 (+1)**: district beds, a mix per vehicle, 13 real wavs captured, no clipping. Not 8: no human has listened, music is 11 moods of one track, one SCRIPT ERROR remains in `test_audio.gd` (OGG cast), `_step_variety` resets pitch every frame.
- **Stability 8**: 0 script errors in all headless runs and probes, MED 79 foes no crash, orphans 0, 60-minute hour PASS (builder). Not 9: one enter_room flake, rendered tests time out at the 140 s default on lavapipe, CI needed reruns, rendered tests leak at exit, memory +9 % over the hour, HIGH probe not run.
- **Store 6**: Play phone art (icon, feature graphic, 12 frames) and a 60-minute fresh-profile run exist; I proved the store test (9/9) but not the hour or low-end gate. Not 7: real low-end headroom is unproven (estimate 43 / 65 ms on a 4x slower core), no tablet / Apple sets or trailer, no rating / privacy review seen.

## Lowest areas
Animation 6, Store 6 (then 7 in everything else except Stability 8).

## Top gaps to reach 8/10 (ranked)
1. **A model and animation pass on the hero, cars and civilians (Animation 6, Visuals 7, Vehicles 7)**: the single most visible weakness in every frame. Replace or upgrade hero / car / civilian meshes (CC0 or own), add a leg cycle with foot contact and idle / talk / sit animation for the terrace people, show it in LOW and HIGH frames and a short video.
2. **Real low-end and store proof (Store 6, Stability 8)**: measure on a real slow phone or a throttled CPU (not an estimate), fix the +9 % memory growth, run the tablet and Apple store sets and trailer, and make the 60-minute hour a CI-able proof with frames. Also make the rendered tests and `enter_room` E6 stable so CI does not need reruns.
3. **Finish the stories and play the rest of the jobs (Missions 7, Vehicles 7)**: story chapter 2 by finger, then play at least 10 of the 17 job kinds with frames (driving and air jobs especially), and give each new job kind a verb or a change in place rather than the same street fight.
4. **Listened-to audio (Audio 7)**: someone has to hear the mix; replace the 11-moods-of-one-track score with distinct tracks per district / ride, fix the `test_audio.gd` OGG cast error and the per-frame pitch set.
5. **More than the core of the city (World 7)**: carry LANTERN ROW and terraces into the other three districts with their own set pieces, denser life (sitting, talking, shop interiors seen from the street), shown in avenue frames, not just at the spawn.
6. **Combat and controls depth (Combat 7, Controls 7)**: a second weapon verb beyond shoot / hurl, flick and multi-touch run of the touch audit, and a tray that does not rely on a timer.
