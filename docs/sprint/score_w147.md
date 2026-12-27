# Wave 147 score (main 3cd62578, the owner's APK)

Scorer: independent reviewer, touch only. Method, strictness and layout as in `docs/sprint/score_w146.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile.

## How it was played, and what was NOT
- Spare checkout at 3cd62578, clean, `godot --import` rerun. Vulkan Mobile on lavapipe under xvfb at 844x390 for rendered runs; every Godot run under `flock /tmp/w137_godot.lock`, own XDG_DATA_HOME. The machine was shared, so no timing here is a measurement.
- City frames: `tools/w146_world_hero.sh`, LOW, MED and HIGH, 8 views each, 24 of 24 (`city/`). Same camera spots as wave 146.
- Gait, people, terrace and car films: `tools/w147_film.sh` MED; I looked at the 8-frame strips, not the video at speed (`hero/`). The wave 146 look (`W147_OLD=1`) filmed the same way for the hero. Crowd line-ups with `tools/w147_people.sh`.
- Jobs by finger, rendered: courier, hijack, chase, convoy, patrol, hack, defend, air race, story chapter 2 (`jobs/`). All reached the result card.
- Wide checks (`logs/wide_summary.txt`): drive PASS, fly PASS, touch audit 6/6 PASS, mix PASS, 0 script errors in these. MED critic probe did NOT finish: the 3200 s harness limit ended it at foe 76 of 79 (67 dropped, 9 bosses alive, all lost hp; wave 146 reached 79). The one "script errors" hit and the 44 "material is null" lines of that row come with that forced end (the hit is the text of the timeout message).
- Tests (`logs/tests.txt`): store, people, veg_gate PASS; hero_feet failed F4 (sprint, 11 contact frames) then passed; memory_tour failed T2 (+276 nodes, limit 250) then passed (+136); hijack drive check failed once rendered (respray bay driven through 0 times, job still paid) then passed twice headless.
- NOT done or not judged: a real phone, a slow CPU, heat; audio heard by a person; HIGH critic probe; full test suite; the 60-minute hour (builder's claim, read only); perf gate (builder's numbers, read only); boss job verbs arena, bounty, boss, vehicle charge, heli extraction, FIRESTORM, HELI RESCUE (not run by me); heli-in-box fix, chase-room fix, tree-trunk fix, hot-spot fixes (read only); APK size; CI (given: green on attempt 2; on attempt 1 chapter 2 timed out twice on LOSE THE AUTHORITY CARS and the first-hour job failed F8, causes unknown. Chapter 2 passed both times here, 42 game s on that step headless).

## What I saw
- **Street and terrace people: the real gain of the wave.** Clothed bodies with faces, hair, coats and legs mid-stride replace the boxes, on LOW too (`city/*_terrace_noon`, `hero/w147_people_strip.jpg`). Terrace people sit with bent legs and hands at the table. Still: low-poly, a small-build sitter sits sunk into the chair (`hero/w147_terrace_strip.jpg`), seated motion is very slight in the strip, standing knees bow outward, umbrellas are flat slabs.
- **New defect: the very tall alien (archetype 6) has a broken neck.** Its 0.3 m extra neck is stretched out of the skinned mesh into a thin bare post with the head at the top (`hero/people_lineup.jpg`, seventh figure; wave 146 look in `people_lineup_w146look.jpg`). Visible in the street (`city/w147_low_aim_fire.jpg`, `w147_low_street_noon.jpg`). No test looks at it.
- **Hero: no visible change.** The walk, run and sprint strips look like the wave 146 look (`hero/w146look_hero_walk_strip.jpg`). The foot lock is real in numbers (walk slide 0.05 to 0.08 cm per m), but stills do not show it. The walk at 1.8 m/s reads as a crouched stalk; boots are large blocks. A dark claw-shaped piece shows under the boot toe on contact (`hero/feet_zoom.jpg`); it is also in the wave 146 look, so old, not new.
- **Cars: the same cars.** Lacquer and arches are hard to tell apart from wave 146 at phone size.
- **Jobs**: all nine runs ended paid. The new street things are weak on screen: a text line ("VOLATILE CORE ON THE STREET", "RAM A CAR"), a ring or pillar; I could not pick out the respray bay, pit ram or gates as objects. Courier was finished on foot in 29 game s. Convoy got away three times before the fourth try (177 game s).
- **One bad frame**: `city/w147_med_street_dusk.jpg`, a civilian's head fills the right half of the screen (nobody fades out close to the camera). One frame in 24, from a tool camera; not confirmed in play.
- **Store**: tablet, iPhone 6.9 and iPad 13 sets exist (`store_sets.jpg`). The trailer (`trailer_frames.jpg`) is 15 s, silent, opens on black, fixed cameras, with people blocking the lens in places. The phone set `play_phone` is still the wave 146 art with the OLD people. The privacy policy still needs publisher name, contact and date (store README).

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | W142 | W143 | W144 | W145 | W146 | W147 | Change |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 0 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 4 | 4 | 6 | 6 | 6 | 7 | +1 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 0 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 7 | 7 | 7 | 7 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 7 | 7 | 7 | 7 | 7 | 0 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 7 | 7 | 0 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | 7 | 7 | 7 | 0 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | 7 | 7 | 0 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 7 | 8 | 8 | 8 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 6 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **5.1** | **5.4** | **5.9** | **6.6** | **6.9** | **7.0** | **+0.1** |

## Why, and what keeps each area below 8
- **Visuals 7 (0)**: better people, everything else as before. Below 8: hero and car meshes unchanged, noon frames hazy and washed out, boxy props and umbrellas, the broken alien neck.
- **Animation 7 (+1)**: civilians now walk, sit and stand with skinned clips and do not skate (2.1 cm per m in the test); hero slide is fixed in numbers. Below 8: hero looks the same and stiff, toe artifact, no start / stop / turn or hit reaction seen to improve, seated people nearly still, video not judged.
- **Controls 7 (0)**: nothing changed; audit 6/6. Below 8: no flick / multi-touch run, 8 discs in the air, tray on a timer.
- **Combat 7 (0)**: job pickups (core, pylon, leap) add a little, no new weapon or enemy behaviour. Below 8: same shoot and run loop.
- **Vehicles 7 (0)**: ram and core chain work by finger; handling, models, damage unchanged; air jobs got no new verb. Below 8: exactly those.
- **World 7 (0)**: same city, map and streaming; people read better (counted under Visuals and Animation). Below 8: same four districts, sparse boxy props, set pieces mostly in the core.
- **Missions 7 (0)**: chapter 2 finished by finger (seen twice), more kinds proven by play. Below 8: the new twists are optional and barely readable, five kinds (rescue, escort, heist, stealth, demolition) never played by finger, chapter 2 timed out twice in CI, only 2 of 12 story chapters proven by finger.
- **Audio 7 (0)**: only an internal pitch write fix. Below 8: nobody has listened, one music track in moods.
- **Stability 8 (0)**: 0 script errors in my runs, drive and fly clean, orphans 0. Not 9: first-hour memory check fails 2 of 5 runs, chapter 2 failed in CI, three checks here failed once and passed on rerun, forest pop-in still load-sensitive, test_full_quick over its time limit.
- **Store 6 (0)**: the missing sets and a trailer file now exist, which is progress. Not 7: trailer not fit to upload, phone set stale, privacy fields blank, and no real slow-phone proof (the builder's own quarter-core simulation is 163 to 188 ms a frame; LOW has 2 draws of headroom).

## Is anything smaller, sparser or missing than wave 146 (02857b3d)?
**No, by every count I made.** No file was deleted and no test removed. Both commits probed the same way (`logs/counts_*.txt`, probe `logs/counts_probe.gd.txt`):

| What (LOW / MED / HIGH) | W146 | W147 |
|---|---|---|
| Crowd pool | 48 / 84 / 96 | 48 / 84 / 96 |
| Crowd alive | 48 / 82 / 92 | 48 / 82 / 92 |
| Crowd within 40 m | 46 / 67 / 63 | 46 / 72 / 76 (one sample each) |
| Near traffic | 72 / 88 / 100 | same |
| Far traffic | 140 / 320 / 700 | same |
| Physical vehicles at spawn | 3 / 5 / 8 | same |
| Fauna, buildings, signs, lamps, props instances | | same |
| Plants in 2835 cells at 5 places, 7 layers | | identical floats |
| Vegetation draw radii per tier | | unchanged in the diff |

Where cost was cut:
- **Vegetation x0.42**: the same plants, computed faster (ground sampled only where a plant can stand). Confirmed by my cell comparison and `test_w147_veg_gate` (765 cells, 34236 plants identical).
- **Crowd**: people more than 3 m behind the camera and hidden slots are no longer sent to the GPU (so instance counts look lower, e.g. near 24 to 15); they still exist and walk. The near and far meshes (855 / 341 triangles) are heavier per person than the old budget comment (about 730 / 250). The 3034-triangle detailed mesh is built but OFF. I did not check a very fast camera turn for a one-frame gap.
- **Invisible-by-design cuts, read only**: ships beyond 700 m move at 10 Hz; pooled animal bodies are freed after 45 s with no live animal and rebuilt later.
- Features: only added. Enemy mix at spawn differed between the two runs (drones / operatives), which is random spawning.

## Top gaps to 8/10 (ranked)
1. **Hero and car models and motion** (Visuals, Animation, Vehicles): new hero mesh or at least fix the toe, an upright walk, visible starts / stops / turns; new car bodies. Free perf budget first (LOW 98 of 100 draws, MED 273.9k of 280k triangles).
2. **Real slow-phone proof and store pack** (Store): measure on a real low-end device; re-shoot the phone set with the new people; a trailer with sound, moving camera, action; fill the privacy fields.
3. **Jobs that look and play differently** (Missions, Vehicles): make each twist a readable object in the world, play the five unplayed kinds, more story chapters by finger, an air verb.
4. **Stability to 9**: find the cause of the F8 memory step and the chapter 2 CI time-out; deflake feet F4, memory T2.
5. **World and people polish**: fix the alien neck (cheap, seen in the street), chair height for small builds, fade near the camera, livelier seated people, set pieces in other districts.
6. **Audio**: a person listens; more than one music track.
7. **Combat and controls**: a second combat verb; flick / multi-touch run.
