# Wave 149 score (main 49b78f09)

Scorer: independent reviewer who built none of the wave, touch only. Method, ten areas and weights as in `score_w148.md`: whole numbers, overall = mean of the 10 areas. Bar: AAA open-world mobile. 8 = a paying player would call the area strong, 10 = best in class.

## Scores

| Area | W147 | W148 | W149 | Plain reason |
|---|---|---|---|---|
| Visuals | 7 | 7 | 7 | Day now looks like day and rooms are lit and furnished, but people and props are still low-poly and flat, and a cafe parasol can cover the top of the aiming view. |
| Animation / feel | 7 | 7 | 7 | The hero stands taller, has proper boots and kills burst apart, but the cape is still a stiff slab, people walk through the hero and no video at speed was judged. |
| Controls | 7 | 7 | 7 | Everything answers to a finger and the audits pass, but there are about 15 controls on foot, the snake types hide behind flicks and a mission label draws over two buttons. |
| Combat | 7 | 7 | **8** | Eight snake types that look and act differently, troopers that shield each other and call a drop ship, and an elite dome that needs PULSE: there are now real choices on screen. |
| Vehicles | 7 | 7 | 7 | Tanks flatten cars and each class leans its own way, but bodies are flat, crash damage looks like patchwork and the tank sits half off the bottom of the screen. |
| World | 7 | 7 | **8** | Free roam, things happening in the streets and 41 kinds of room with people and things to do; the street events themselves read weakly. |
| Missions | 7 | 7 | 7 | Chapter 3 now ends in a set piece and demolition has a falling tower, but most jobs are short, locks are one tap and only some story chapters are proven by finger. |
| Audio | 7 | 7 | 7 | New snake sounds and a trailer with the game's own sound; no person has listened to any of it. |
| Stability | 8 | 8 | 8 | CI is green, the perf gate passes and my runs had no script errors, but CI needed several rounds, some tests are flaky and no real phone has run it. |
| Store-readiness | 6 | 6 | 6 | A real-play trailer exists but the phone HUD covers much of it; tablet and Apple shots are old, privacy fields are blank, no device proof. |
| **Overall (mean)** | **7.0** | **7.0** | **7.2** | |

Combat and World rest on frames and finger-driven tests, not on a person playing for feel. Your own testing should be trusted over these two numbers if they disagree.

## What I checked
- Spare checkout detached at 49b78f09, `godot --import` (0 script errors). Vulkan Mobile on lavapipe under xvfb at 844x390, every run under the shared lock.
- CI read from the GitHub API: every job on 49b78f09 succeeded (`release` skipped); Android run 52014929423 succeeded; artifact 17938302824, 352,265,509 bytes, expires 2027-03-26.
- Frames looked at: new game start (LOW, MED, HIGH), city views at the wave 146 spots on all three tiers, start street at noon / dusk / night / night rain on all three, 41 rooms (MED), street events, the eight snake webs on a trooper and on the street, demo pages, rides (cars, tank, gunship, bus, bike, jet), BOSS-LITE by finger, combat / demolition / chapter 3 test frames, the new trailer (still frames).
- 56 test files run locally: 54 passed first time, 2 failed once and passed both reruns (`score_w149/runs.txt`). 0 script errors.
- Perf gate (staged view): LOW 98/100 draws and 137,850/160k triangles, MED 123/140 and 229,227/280k, HIGH 142/160 and 333,154/430k, all OK. LOW has 2 draws to spare.

**Not checked:** a real phone (speed, heat, memory, touch feel); installing the APK; anybody hearing the audio; the full test suite locally; the air-view part of the perf gate; the MED critic (boss) probe; handling by hand; video at speed; the boat (my capture ran out of time); the HIGH start run past its first view (my time limit).

## What got better
- **Start of the game.** A new game opens at 15:24 in clear sun instead of 21:00 in rain (`score_w149/start.jpg`). This is the biggest first-impression gain.
- **Rooms.** From dim boxes to lit, coloured, populated rooms, with sit, dance, rob, hack and vault actions (`rooms.jpg`).
- **Snake types.** Each web has its own colour and pattern and is readable at phone size (`webs.jpg`).
- **Fights and set pieces.** Phase dome, shield link, drop ship, falling fuel tower, the relay spire's eye and fall (`fights.jpg`).
- **FREE ROAM and demo mode.** A title card for free roam; demo pages for every job, power, vehicle and a CAPABILITIES page.
- **Shop windows** show rooms inside; chairs, parasols and tree crowns are rounder near the camera.
- **Budget.** More triangle room than in wave 148 on all three tiers.

## Bugs found
1. **Camera goes inside cafe parasols.** A large flat canopy covers a quarter to half of the screen. Reproduce: in the city, walk about 2 m past a cafe table set and hold AIM (camera 2.0 m high, 0.94 m from the pole). Staged half-screen case: `W144_VIEWS=aim_fire tools/w146_world_hero.sh x 0 /tmp/x` (also 1 and 2). `bug_parasol.jpg`. With `W149_OLD=1` the canopy there is dimmer and leaves more of the street visible.
2. **A civilian's head fills a third of the screen** (MED `street_dusk` view). Open since wave 147, still there (`city_w148_vs_w149.jpg`, middle row).
3. **The "TARGET!" marker draws over the MORE and pause buttons.** Reproduce: `dev_w149_street.gd` with `SHOTS_Q=1`, the dance frame in the club with the officer mission active (`bugs_hud_tank.jpg`, top).
4. **The tank is half off the bottom of the screen** while driving: only the turret and rear deck show. Reproduce: demo VEHICLES, tank, ENTER, push the stick up (`bugs_hud_tank.jpg`, bottom). The camera code did not change in this wave.
5. **People pass through the hero, and he stands inside bistro chairs** (HIGH `run_a`, the parasol probe). Old behaviour.
6. **`test_w149_dogfight` D4 is flaky:** 1 of 3 local runs shot down 1 of 2 bandits in 200 game s and hit the 140 s limit; the other two took 68 and 119 s.
7. **`test_w149_handling` H1 is flaky:** 1 of 3 local runs, the second parked car had been moved far off (to -42, -88), so the tank flattened only 1 of 2.
8. **A pouncer's leap ignores height** (`specialist.gd` `_move_pouncer`), so it can bite a hovering helicopter. Reported by the integrator; I confirmed the flat distance in the code, not in play.

## Ranked gaps to 8/10
1. **Run it on a real phone** (Stability, Store, and a check on everything else): speed on a weak phone, memory and heat on a strong one now that it starts on HIGH by itself, load time.
2. **Camera and near things** (Visuals, Controls): keep the camera out of parasols, fade people and props close to it, frame the tank higher.
3. **People and street finish** (Visuals, Animation): better character models, umbrellas that are not flat blocks, a cape that moves, chairs and people the hero cannot pass through; judge it in video.
4. **Thin the HUD** (Controls): fewer buttons on foot, markers that avoid buttons, a visible way to the snake ring besides the flick.
5. **Vehicle surfaces and handling** (Vehicles): shaded bus and truck panels, damage that is not patchwork, handling changes a driver can feel, not only a lean.
6. **Missions with their own play** (Missions): locks that differ, longer jobs, the remaining story chapters by finger.
7. **Listen to the audio** (Audio): a person plays with sound on; fix what is heard.
8. **Store pack** (Store): trailer with less HUD and fewer repeated radio lines, new tablet and Apple shots, publisher, contact and date filled in, a signed release build.
