# Wave 148 score (main c2a7a28f)

Scorer: independent reviewer, touch only. Method, strictness and layout as in `docs/sprint/score_w146.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile. Wave 147 was scored in `score_w147.md` (main 3cd62578), so its column is kept and "Change" is against it.

## How it was played, and what was NOT
- Spare checkout at c2a7a28f, `godot --import` rerun (0 SCRIPT ERROR). Vulkan Mobile on lavapipe under xvfb at 844x390 for rendered runs; every Godot run under `flock /tmp/w137_godot.lock`, own XDG_DATA_HOME. The machine was heavily shared, so no timing here is a measurement.
- City frames (`tools/w146_world_hero.sh` bot): LOW, MED and HIGH, 8 views each, 24 of 24 (`city/`). Same camera spots as waves 146 and 147.
- District rows (`bot_w148_rows`): LOW 20 of 20, MED 20 of 20, HIGH 16 of 20 (my 900 s limit cut the last four views of the fourth district) (`rows/`).
- Hero and car films (`bot_w148_film`): MED all takes, wave 147 look (`W148_OLD=1`) for comparison, HIGH stills. I looked at 8-frame strips, not video at speed (`hero/`, `cars/`).
- PULSE, ward, WARP and the four driving verbs rendered (`verbs/`, verbs at MED and HIGH, staged by the builder's scripts). People line-ups (`people/`).
- Jobs by finger, headless: rescue, escort, demolition, stealth, heist, courier, hijack, chase, convoy, plus AIR RACE with WARP. All reached their end (`logs/jobs.txt`); the convoy got away twice before the third try (113 game s). No rendered frames of these runs.
- Tests (`logs/results.txt`): all 16 `test_w148_*` files I ran, vehicle HUD, six touch audits and the mix test passed on the first run; 0 SCRIPT ERROR lines in them. `test_w147_store` first failed because my checkout left `docs/` out; with the files present it passed 8 of 8.
- Wide checks: drive PASS (sedan 40 s, 606 m, top 22 m/s, orphans 0), fly PASS (city / mountain / river at two hours, orphans 0), mix PASS with the Master bus recorded (`wide/mix.wav`, `wide/mix_levels.txt`). The MED critic probe did NOT finish: my 2400 s limit ended it at foe 55 of 79 (45 dropped, the 10 alive are the bosses, all lost hp). The one "SCRIPT ERROR" hit in its log is the text of the timeout message.
- CI on c2a7a28f (read from the GitHub API): every job green, including "First hour (60 game minutes)"; `release` skipped. It took four CI fix rounds to get there (commit log).
- NOT done or not judged: a real phone, a slow CPU, heat; audio heard by a person (nobody has); HIGH critic probe; full test suite locally; perf gate and throttled-CPU numbers (builder's, read only); handling feel by hand; the other story chapters.

## What I saw
- **A district row in each quarter: the biggest visible gain.** SPICE BAZAAR, FORGE ROW, WASH LANE and HALO WALK each have a gate, their own things overhead, lit shops with a keeper, tables and people talking (`rows/sheet_rows_*.jpg`), on LOW too. Still: shop rooms are flat boxes with one person; from the avenue a row is a small sign; the ring of the HALO WALK gate sits over the word "HALO" and makes it hard to read (`rows/low_d3_walk.jpg`); one MED walk view is mostly a flat dark slab (`rows/med_d0_walk.jpg`, tool camera, not confirmed in play).
- **Cars: new bodies and damage that reads.** Pillars, shut lines, grilles, lamps and plates; crumpled, scraped fronts where wave 147 showed an almost clean car; black skid marks under braking; a crouch and roll that the strips barely show (`cars/`). Still: large flat single-colour panels, the damage at close range looks like a patchwork pattern (HIGH crash in `cars/old_med_high.jpg`, row 3, where the camera also sits against the car), tyre smoke is round white blobs.
- **Hero: a small gain.** The landing crouches and settles (`hero/med_land.jpg`), starts and stops lean a little. The new suit details (holster, knee pieces, boots) are hard to tell from wave 147 at phone size (`cars/old_med_high.jpg`, rows 1 and 2). The cape and pack still read as one stiff slab from behind.
- **PULSE and wards: a real second verb.** Test numbers: the ward took 4 s of fire (600 to 431) and the trooper's health did not move; one PULSE dropped the ward, hurt and threw him 3.3 m. The disc is small and crowded under JUMP / FIRE, and in my rendered cast frame the wave itself is not visible (`verbs/sheet_verbs.jpg`). WARP jumps a craft 130 m with a light tunnel.
- **Job verbs now show.** Boost gate, clean plates, pit ram and core chain each draw a wave front and a banner, readable at MED and HIGH. The five foot locks are one tap on the same disc.
- **People**: the alien neck from wave 147 is fixed (`people/sheet_people.jpg`). Standing knees still bow outward.
- **Still there from wave 147**: a civilian's head fills the right half of `city/w148_med_street_dusk.jpg` (nothing fades near the camera). The HIGH and MED city frames are hazy and washed out at noon.
- **Audio**: nine new tracks (a district or a ride each); the engine test shows each plays where it should, nine tempos, no clipping. Mix run: footsteps +3.3 dB over the score, blasts 16.9 dB over it, score ducks to -35.6 dB, peak -1.0 dBFS. Recorded, not heard.
- **Bosses (MED, 12 s)**: warden -20 %, overseer -50, smelter -36, bulwark -21, hound -53, skimmer -58, phasewright -45, mech_colossus -50, sea_leviathan -57, air_gunship -55. hive_warden was not reached before the cut.
- **Store**: phone set and trailer were re-shot after the wave 147 score (new people). The trailer (15 s) has no audio stream and mostly fixed street cameras. `docs/PRIVACY_POLICY.md` still has [PUBLISHER NAME], [CONTACT EMAIL] and the date blank.

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | W142 | W143 | W144 | W145 | W146 | W147 | W148 | Change |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 7 | 0 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 4 | 4 | 6 | 6 | 6 | 7 | 7 | 0 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 7 | 0 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 7 | 7 | 7 | 7 | 7 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 7 | 7 | 7 | 7 | 7 | 7 | 0 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 7 | 7 | 7 | 0 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | 7 | 7 | 7 | 7 | 0 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | 7 | 7 | 7 | 0 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 7 | 8 | 8 | 8 | 8 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 6 | 6 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **5.1** | **5.4** | **5.9** | **6.6** | **6.9** | **7.0** | **7.0** | **0.0** |

No number moved. Wave 148 improved things inside several areas (most in World, Vehicles, Combat and Missions), but none of them reaches what an 8 means against an AAA open-world phone game.

## Why, and what keeps each area below 8
- **Visuals 7**: new car bodies and district rows. Below 8: hero and civilians read as low-poly figures, flat painted window walls and boxy props fill the street views, flat shop rooms, washed-out haze, the near-camera head.
- **Animation / feel 7**: landing, start and stop weight added. Below 8: the change is small on screen, the hero is still stiff with a slab cape, knees bow, video at speed not judged.
- **Controls 7**: multi-touch test passes, tray folds on a drive input instead of a timer, audits pass (531 checks). Below 8: about 14 controls on foot, the new PULSE / WARP disc is small and squeezed in, no real hand has tried it.
- **Combat 7**: PULSE plus warded troopers answers "no new weapon or enemy behaviour". Below 8: one button and one enemy variant on top of the same shoot and run loop; wards are only some troopers from heat 2; the cast is weak on screen; bosses have no new behaviour.
- **Vehicles 7**: bodies, damage, skid marks, body motion, an air verb. Below 8: simple flat panels, speckled damage up close, blob smoke, near traffic flat in colour, handling not reworked or judged.
- **World 7**: every district has its own street and people. Below 8: same map and four districts, rows are short set pieces that look small from the road, rooms sparse, the streets between them are unchanged.
- **Missions 7**: nine jobs plus the air race finished by finger in my runs, the first hour green in CI. Below 8: the five locks are the same single tap, jobs are short (20 to 162 game s), only 2 of 12 story chapters proven by finger.
- **Audio 7**: much more music. Below 8: no person has listened to any of it, and all of it is composed by script from one SoundFont.
- **Stability 8**: 0 script errors, every test passed first time here, CI green. Not 9: four CI rounds were needed, the builder's hour memory run can still cross the node limit on a bad roll, x4 throttled frames of 81 to 98 ms (builder's simulation), no real device.
- **Store 6**: all screenshot sets present and the phone set current with the new people. Not 7: no real slow-phone proof and a quarter-core simulation at about 11 frames a second, trailer silent, privacy fields blank, the store art does not show the district rows.

## Ranked gaps to 8/10
1. **Real slow phone** (Store, Stability): run on a real low-end device; move the heavy per-frame systems out of GDScript if it confirms 80 ms and more.
2. **Street-level surface quality** (Visuals, World): real facades and props instead of painted flat walls, furnished shop rooms, less noon haze, fade people near the camera, fix the HALO WALK gate sign.
3. **Hero and car finish** (Visuals, Animation, Vehicles): a hero that reads differently at phone size, moving cape, upright knees, shaded car panels, better damage and smoke, coloured detail on near traffic; judge it in video.
4. **Combat that shows** (Combat, Controls): a PULSE you can see, more than one enemy behaviour that asks for it, boss moves; thin the on-foot HUD and give PULSE a proper size.
5. **Missions with their own play** (Missions): locks that differ from each other, longer jobs, the other ten story chapters by finger.
6. **Listen to the audio** (Audio): a person plays with sound on and fixes what is heard.
7. **Store pack** (Store): trailer with sound, moving camera and the new cars and districts; fill publisher, contact and date.
