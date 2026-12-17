# Wave 144 score (main 7fde9a4e)

Scorer: independent reviewer, touch only. Method and strictness as in `docs/sprint/score_w143.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile.

## How it was played, and what was NOT
- Fresh hardlinked copy of `godot/` imported (kept outside the repo, nothing from it committed). Vulkan Mobile on lavapipe under `xvfb-run -s "-screen 0 844x390x24"` at 844x390 (LOW quality), every Godot run under `flock /tmp/w137_godot.lock`. Audio not heard (dummy driver); the SFX bus level is recorded in play instead (below).
- **Run 1, plain walk frames of the hero** (`tools/w144_hero_city.sh`, HUD off, no blasts): run_a, run_b, aim_fire, hit, vault, street_noon, street_dusk, avenue_noon. 8 of 8 frames saved. `score_w144/city/`.
- **Run 2, hero-driven play** (`test_w144_prove_play.gd`, rendered, C_FPS=7, RESULT PASS, real fingers only): a finger on ENTER seats the hero in a tank; he aims by finger and presses the tank FIRE by finger (1 shell, 4 blasts, ord_tank_he r 10.5, aim error 2.4 deg), the sedan he hit is alight and a burning husk, his own fires 2; then MORE + ULT by finger casts `ult_mega` (quantum), the sedan 10 m away burns, his own fires 4. SFX bus recorded during each: tank shell peak -14.3 dB (energy 0.097), ULT peak -10.2 dB (energy 0.158). Then three jobs from the board by finger. `score_w144/prove/`.
- **Run 3, GOALS by touch** (`test_w144_goals_touch.gd`, rendered, PASS, 25 checks): finger on the minimap opens the map, a finger on GOALS opens the list, a finger on VISIT A SHOP routes the GPS (waypoint set, list closes, route drawn), a finger on DROP 10 VAEL answers "ANYWHERE", NOW clears the own route, ENTER in a car gives "GOAL DONE 1 / 8 NEXT ..." as an important HUD toast. `score_w144/goals/`.
- **Run 4, critic probe** (`dev_w136_critic.gd`, fingers only, LOW, C_FPS=7, phases walk, map, foes; RESULT PASS): walk reached its street; minimap opened by finger, ZOOM x3, CLOSE; **all 79 foes: 69 DROPPED, 10 ALIVE after 12 s (all are big bosses, every one lost hp)**. **0 "Parameter material is null" in this run, the prove run and the goals run** (W143: 44). Orphans 0 after every phase (W143: 126 after veh). `score_w144/probe/`.
- **Run 5, headless**: `test_w144_hero_anim` PASS (tree with run / aim / recoil / hit_l / hit_r / vault; recoil throws the head 15.8 cm, a 30 hp hit 30.3 cm away from the hit), `test_w144_boss_amp` PASS (smelter 8448 -> 6263, hound 6336 -> 4505, skimmer 6688 -> 4748, sea_leviathan 5760 -> 3442, deep_kraken 5120 -> 2665 by finger in 12 s).
- **Not done (a gap, not a pass)**: the sedan DRIVE phase, MED / HIGH probe, flights, bank / slope, flick / multi-touch, heat rides, touch audit, perf gate, CI. Motion was judged from single frames and numbers, not from video. The three jobs of the job phase were started by finger and finished by set-up (the probe completes them), so the streak card is a real card with a real streak line, but the job was not fought through. Audio not heard. No fresh-profile full first hour was played end to end. The exit still prints leaked RIDs (188 UniformBuffer, 4 Texture, 3 TextureStorage) at quit.

## Does the game feel amped?
Closer, and now seen from the hero's own hands.
- **Hero-driven fire: PROVEN in frames.** `prove/c136_LOW_amp_tank_aim.jpg` (tank, TANK CANNON 40, COAX 300, FIRE under the thumb), `amp_tank_2s.jpg` (his shell has hit: black smoke, three flame columns over the street and a burning car), `amp_ult_3s.jpg` (ULT: orange fire wall at the screen edge, a burning car and fire behind the hero). W143's gap "no run pressed FIRE inside a frame" is closed for the tank and the ULT.
- **Hero animation: visible in plain walk frames.** `city/scorer_low_run_a.png` / `run_b` show a leaning sprint with swung arms and cape; `aim_fire` shows the hero close, braced, rifle up, a tracer and muzzle flash, head turned toward the target; `hit` shows a hero turned and staggered; `vault` a mid-vault dive. This is a real step from W143's one pose. Not more: still low-poly, stiff silhouette, and one still per clip.
- **Bosses: much better.** em:smelter -30 percent in 12 s (W143 -4), hound -37 (-6), skimmer -46 (-6), bulwark -34, overseer -49, phasewright -67, sea_leviathan -68, hive_warden -36, mech_colossus -26. Still weak: air_gunship 5440 -> 5062 (-7) while it took 169 hero hp. No foe takes 0.
- **Water foes** stay fixed: reef_lurker dropped 4.8 s, kraken_arm 4.0 s, deep_kraken dropped in 6.8 s.
- **HUD** is the loudest thing on screen in the ULT frame (about 16 buttons plus the floating label), see Controls.

## Checks of the wave 144 changes
| Change | Evidence | Verdict |
|---|---|---|
| Hero run / aim / recoil / hit-react / vault animation | 8 plain walk frames; hero_anim PASS (head kick 15.8 cm, hit 30.3 cm) | PROVEN (stills + numbers) |
| City mood change (small) | street_noon / street_dusk / avenue_noon frames | SEEN, small: still the same flat toy-box |
| Heavier blasts | tank shell r 10.5, ULT blast, smoke + flame columns in frames | PROVEN |
| Heavier boss damage | probe: 10 bosses lose 7 to 68 percent in 12 s; boss_amp PASS | PROVEN (gunship still 7) |
| Hero fires a tank shell and a quantum blast by finger, burning car | prove_play PASS, frames, bus peaks -14.3 / -10.2 dB | PROVEN |
| Mission streak card and HUD line in play | `job_card_1_streak.jpg` "STREAK x2 NEXT JOB +20% PAY", `job_play_1.jpg` "STREAK x2 THIS JOB +20% PAY" | PROVEN (job completed by set-up) |
| Goals list on the map by touch | goals_touch PASS, 9 rows, route to shop, GOAL DONE toast | PROVEN |
| First-hour flow (pulse, 25 s hint, GOAL DONE n / 8) | pulse and toast checked in the test | PROVEN in test, not a full hour played |
| Orphan leak fix | orphans 0 after walk / map / foes, amp, job | PROVEN |
| "Parameter material is null" | 0 in probe, prove and goals runs (W143: 44) | PROVEN gone in these paths (builder says 4 remain on freeing em:hound in a flow probe, not seen here) |

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | W142 | W143 | W144 | Change |
|---|---|---|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 5 | 0 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 4 | 4 | 6 | +2 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 0 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 7 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 7 | 7 | 0 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 0 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | +1 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | +1 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 7 | +1 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 5 | 5 | 5 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **5.1** | **5.4** | **5.9** | **+0.5** |

## Notes per area
- **Visuals 5**: the hero reads better close up (`scorer_low_aim_fire.png`) and the burning-car frames are strong, but the city outside a blast (`scorer_low_street_noon.png`, `probe/c136_LOW_walk_1.jpg`) is the same flat low-poly toy-box with a heavy HUD over it; the mood change is small. Held.
- **Animation / feel 6 (+2)**: the hero now runs, aims, recoils, flinches and vaults in frames and the numbers (head kick 15.8 cm, hit 30.3 cm, run blend, vault dive). Not higher: no video judged, stills only; the gait is still low-poly stiff; vehicles, foes and civilians animate as before.
- **Controls 6**: goals list is finger size (rows 46 px) and works by touch; the map's own column buttons are 35 real px; heli / plane HUDs and the ULT frame are crowded. Held; no flick, multi-touch or audit this run.
- **Combat 7**: bosses now take 26 to 68 percent in 12 s and all water foes die, the hero's own blasts burn cars. Held at 7: air_gunship loses 7 percent, the hero-fired weapons were shown for the tank and ULT only, no long fight was played through.
- **Vehicles 7**: the tank by finger fires, hits and burns the sedan; the drive phase and the other vehicle weapons were not re-run this wave. Held.
- **World 5**: the GOALS list helps navigation, but nothing in the world is new for 9 waves: same districts, same props.
- **Missions 6 (+1)**: the streak is seen on the result card and on the HUD during a job, plus the goals list for the first hour. Not higher: same job types, jobs finished by set-up in the probe, no new mission content.
- **Audio 5 (+1)**: the SFX bus was recorded in play (shell -14.3 dB, ULT -10.2 dB, both non-silent), so blasts make sound. Still not heard by a person, no music / mix judgement.
- **Stability 7 (+1)**: 4 rendered runs, 4 RESULT PASS, 0 script errors, 0 material errors, orphans 0 after every phase. Not higher: leaked RIDs at exit remain, the builder reports 4 material errors when em:hound is freed (not reproduced here), no MED / HIGH or CI run.
- **Store 5**: first-hour pointer and goals list exist; nothing else store-facing (icons, privacy, rating, onboarding length) was seen to change.

## Lowest areas
World and Store: 5 each (Visuals 5, Audio 5 close behind).

## Top 3 gaps to reach 8/10
1. **A city and world worth seeing (Visuals 5, World 5)**: the hero is now animated but the streets are a flat toy-box under a dense HUD; the 8/10 bar needs materials, lighting and prop density on facades and roads, new districts or set-pieces, and a declutter of the ULT / combat HUD (about 16 buttons on screen), shown in plain walk frames.
2. **Missions that are played, not set up (Missions 6, Store 5)**: same job types for 9 waves; add a mission that is fought through by finger in the probe (objective, enemies, payoff, streak) and one more kind of job, then play a fresh-profile first hour end to end (title, training, first job, goals) as the store reviewer would.
3. **Heard and wide verification (Audio 5, Stability 7, Vehicles 7, Controls 6)**: a real audio capture of the mix (music, blasts, footsteps), the drive / flight / MED / HIGH / touch-audit passes rerun on this build, fix the em:hound free error and the exit RID leaks, make the air_gunship boss and the 35 px map buttons fit the same bar.
