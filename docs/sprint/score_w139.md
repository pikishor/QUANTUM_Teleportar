# Wave 139 score (main 5e57e9bd, CI green)

Scorer: independent reviewer, touch only. The method and strictness are the same as `docs/sprint/score_w138.md`. Calibration: the owner rated wave 135 at 4/10, and the bar is AAA open-world mobile (Genshin Impact, GTA San Andreas / Vice City mobile, Honkai Star Rail, Asphalt 9 for cars). Scores are strict and use whole numbers. The overall score is the mean of the 10 areas.

## How it was played
- The real main scene (`Game.force_touch`) was played by fingers only, through the wave 136 critic probe (`godot/tests/dev_w136_critic.gd` on top of `dev_w135_critic.gd`, fingers from `tests/w116_fingers.gd`).
  - It ran from a temporary copy of `godot/` outside the repository. The only change to play was the viewport: **844x390** instead of 1200x540.
  - The probe in main now prints, for each foe, the worst loss in any 2 s of **game** time (`Player.hurt_clock`, added by w139-damage). This score reads that column. The old pass counter is not comparable with W138's "worst 2 s" numbers (w139-damage showed one W138 "2 s" was about 10 game seconds).
  - The copy also printed diagnostic lines that change nothing in play: for each vehicle, whether it was still there when the hero reached it, which vehicle ENTER took, and how often a ray from the chase camera to the vehicle was blocked.
  - The copy could also hold the police heat at a set level at the start of each ride (`C_HEAT`), to test the wave 139 vehicle fix on purpose instead of hoping a heli flight raises it.
  - A second temporary probe drove, by real `InputEventScreenTouch` (`tests/touch_audit_lib.gd`): the title, PLAY, the snake kit (a swipe on BLAST to change species, a tap on BLAST to throw), PAUSE, EXTRAS, ABORT TO MENU, CONTINUE and NEW GAME twice.
  - The boot splash was captured from the X screen while the game started.
  - The copy was deleted afterwards and nothing from it was committed.
- Every run used the Vulkan Mobile renderer on lavapipe under xvfb, with `flock /tmp/w137_godot.lock`. There were 15 processes (4 of them short probe set-up runs) and about 80 minutes of play.
- **LOW**:
  - walk, a 40 s drive in a sedan, flights over the city, mountain and river at 150 and 400 m, at 9 h and 18.3 h, and the map;
  - **all 79 foes**, in one process with no timeout;
  - vehicles, 20 rides over two processes:
    - the W138 run 1 order with no heat set: sedan, sport, bike, heli, tank, skiff, van, quad, then the river skiff;
    - in a fresh process, **heat held at 2.5 stars** at the start of each ride: van, quad, tank, bike, scooter, rover, apc, sedan, sport, heli, quad, van (12 rides);
  - menus, saves and the snake kit (three processes).
- **MED**:
  - walk, drive, flight at 9 h and 18.3 h, and the map;
  - 11 foes, the same as W138: brute, stalker, pouncer, bulwark, hivemother, broodmother, strider, shield bearer, sand leviathan, air gunship, storm drake;
  - 8 vehicle rides **with heat at 2.5** plus the river skiff, in the same process as the foes;
  - menus, saves and the snake kit.
- Frames are in `docs/sprint/score_w139/`. Single 844x390 frames are named `<TIER>_<phase>.jpg`, and `sheet_*.jpg` are contact sheets. `sheet_LOW_snakes_6species.jpg` is from a set-up run of the snake probe in which all six species were thrown.
- Not done this time: the bulwark alone to its death, and the ABOUT, privacy and OPTIONS pages. None of these changed in wave 139.
- Audio could not be heard: the run fell back to the dummy driver.
- Code evidence comes from the wave 139 logs: `docs/sprint/progress/w139-damage.md`, `w139-snakes.md`, `w139-vehicles.md` and `w139-integrator.md`, and from commit 5e57e9bd (the fall guard).

## Checks of the wave 139 changes in play

| Change | In play at 844x390 | Verdict |
|---|---|---|
| One damage cap on every source (W138: worst 2 s up to 148 to 154 hp against a cap of 40) | Every foe pass reports the worst loss in any 2 game seconds. **No foe went over 40**, LOW (79 foes) or MED (11):<br>- sand leviathan 40 (LOW, 402 hp over 40.7 game s; MED 343 hp over 40.8 s);<br>- mountain titan 40, broodmother 40 (LOW and MED), storm drake 40, air gunship 40, em:skimmer 40;<br>- every other foe 0 to 39.<br>The cap reads as fair now: a hero at 100 hp lasts more than 4 s against anything. | FIXED |
| A pouncer that can be shot (W138: dropped in 2 of 4 runs) | **Dropped 2 of 2**: LOW in 0.8 s (hero lost 18 hp), MED in 1.4 s (0 hp). It moved 6.5 to 8.9 m and stayed in front of the gun (`LOW_foe_em_pouncer.jpg`, `MED_foe_em_pouncer.jpg`). Two runs is a small sample; the builder's own count is 8 of 8 headless and 4 of 4 under xvfb. | FIXED (small sample) |
| The car the hero walks to is kept under police heat (W138: the 7th was pooled under 2 stars) | Over 3 processes, **the car was still there, unmoved, at the hero's arrival in 27 of 28 rides**. That includes LOW heat 2.5 for 12 rides in a row (the 1st to 12th vehicle of that session) and the 9th and 10th rides of the W138 order.<br>The one car gone: the MED van, the 7th ride, while the hero was still seated in a police interceptor from the ride before (see the next row). That is a follow-on, not a fresh pool. | FIXED in the cases tried, one follow-on loss |
| ENTER no longer takes a passing police car | **Not fully.** MED, heat 2.5, 6th ride: the hero walked toward the skiff, a stopped VAEL PATROL roadblock car stood in his path ("HIJACK VAEL PATROL" under him), and **ENTER put him in `Car_interceptor` while the skiff stood 3.2 m away** (`MED_veh_skiff_0near.jpg`). The w139-vehicles log says a stopped police car (under 1.5 m/s) is still offered on purpose. In play that is the same symptom a player sees.<br>In addition, at 4 to 5 stars in LOW, ENTER **did not seat the hero in 2 of 12 rides** with the car 1.0 to 1.5 m away: the scooter offered no ENTER at all, and on the sport ENTER was shown, pressed and did nothing (`LOW_heat_veh_scooter_0near.jpg`, `LOW_heat_veh_sport_0near.jpg`). No police car was taken in those two. | PARTLY FIXED: moving patrols are no longer taken; stopped roadblock cars still are, and ENTER sometimes fails at 4 to 5 stars |
| Snakes (slither, head, jaw, tongue, hand gestures, voices, swipe to pick the species) | All six species thrown by a finger tap on BLAST in one run (`sheet_LOW_snakes_6species.jpg`). In every throw the hero played the sling with the left hand at full weight (1.00) and the burst came.<br>- The **swipe on BLAST** changed the species in 5 of 6 tries (no throw, the name on the button changed, "FROST 3"). The **swipe back down** returned in only 1 of 5 tries; in the other 4 the species stayed. The kit test passes, so the cause may be the probe's timing, but it was seen 4 times by finger.<br>- Near any stopped traffic the context slot under the thumb **flips from BLAST to ENTER / HIJACK**. In 6 snake runs, a finger meant for BLAST seated the hero in a car in 3, and in the other 3 BLAST had already turned into ENTER before a throw (`LOW_snake_slither_b.jpg` shows him in a sedan).<br>- On screen the snakes are small. At 844x390 the frames show the burst domes and ground rings far more than the bodies. One purple body is visible at a few metres; the head, jaw and tongue cannot be read at play distance (`sheet_LOW_snakes_now.jpg`).<br>- Voices: the hiss counter read 0 in my runs (dummy driver, and not every species was thrown with sound on). Not confirmed. | BUILT; reads weakly at phone size; the slot swap is a control fault |
| Terrain fall-guard fix | Not visible in play: every walk, drive, flight and skiff run stayed on the ground (0 falls, "under ground" 0 for land foes). It is a CI fix for a far-chunk drop (commit 5e57e9bd, fail-first test). | FIXED in code; no change seen in play |

## Scores

| Area | W136 | W137 | W138 | W139 | Change |
|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 0 |
| Animation / feel | 3 | 3 | 3 | 3 | 0 |
| Controls | 4 | 5 | 5 | 5 | 0 |
| Combat | 4 | 5 | 5 | 6 | +1 |
| Vehicles | 4 | 4 | 5 | 5 | 0 |
| World | 5 | 5 | 5 | 5 | 0 |
| Missions | 3 | 4 | 4 | 4 | 0 |
| Audio | 3 | 4 | 4 | 4 | 0 |
| Stability | 6 | 6 | 6 | 6 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 0 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **+0.1** |

Wave 139 fixed the biggest combat fault that score_w138 found: damage is now capped from every source, and in play no foe passed 40 hp in any 2 game seconds. The pouncer now drops. That lifts Combat by one.

Nothing else moves:
- Vehicles: the kept car works, but ENTER still takes a stopped police car at a roadblock over the vehicle the hero walks to, and fails in 2 of 12 rides at 4 to 5 stars. Seated rides: 24 of 28 (W138: 30 of 32). Tank and bike stalls are unchanged.
- The snakes are the wave's one piece of new content. At phone size they read as domes and rings more than as snakes, and the BLAST slot shares its place with ENTER, so a tap meant for a throw can put the hero in a car.
- Look, hero animation, missions, sound quality and the store work are unchanged.

---

## 1. Visuals: 4 (W138 4)
Evidence:
- `sheet_LOW_play.jpg`, `sheet_MED_play.jpg`: the same neon street, the same toy cars with flat paint, the same smeared mountains (`LOW_fly_mount_h90_150.jpg`, `MED_fly_mount_h183_150.jpg`) and the same carpet of equal boxes from 400 m (`LOW_fly_city_h90_400_side.jpg`).
- `LOW_drive_02.jpg`: the sedan stands at 0 km/h against a long grey slab with the camera close in, the W138 clipping look again.
- Snakes: the frames show glowing domes and ground rings in the species colour (`sheet_LOW_snakes_6species.jpg`). The new wedge head, fins, jaw and tongue are too small to read at 844x390.
- `boot_splash.jpg`, `boot_loading.jpg`: clean and on brand, unchanged.

Top 3 gaps:
1. Vehicles and props are low-poly with flat materials.
2. Terrain, rock and water have no surface detail at play distance; the skyline is all one height.
3. LOW is soft and flat-lit; the camera still ends up against untextured walls.

To raise it by 2: the art pass that was planned for wave 139 and did not happen. One lighting and post rig with sharpening on Mobile, PBR terrain, rock and water, real models for the 10 most-seen vehicles, a varied skyline, and a camera that never shows collision proxies.

## 2. Animation / feel: 3 (W138 3)
Evidence:
- New: the hero plays a cast gesture for every snake throw (sling, left hand at weight 1.00 within 0.2 s, all six species). Snakes follow a track-following spine with per-species gaits (w139-snakes).
- The hero still shoots in one stiff pose with no aim offset (`sheet_LOW_foes.jpg`). There is no mocap.
- Vehicles: the tank still reads 0 km/h in every frame (`LOW_veh_tank_2.jpg`, `MED_veh_tank_2.jpg`); the MED bike again ends at 0 km/h with BACKING OUT against a car (`MED_veh_bike_3.jpg`).

Top 3 gaps:
1. No mocap: gaits, aiming, reloading, getting in and out of vehicles and hit reactions are procedural.
2. Thin impact: no stagger, no hit-stop (the snakes spec's hit-stop row was not built).
3. Vehicles have no body motion or crash response.

To raise it by 2: a CC0 mocap set in blend trees with foot IK, hit-stop and stagger, vehicle body pitch and roll, and a haptics check on a real phone.

## 3. Controls: 5 (W138 5)
Evidence:
- By finger, LOW and MED: stick, swipes, FIRE, ENTER, EXIT, GAS, UP, FLY, the minimap, ZOOM 1/2/4, CLOSE, PLAY, PAUSE, EXTRAS, ABORT TO MENU, CONTINUE (credits 4321 kept) and NEW GAME twice ("TAP AGAIN: ERASE SAVE" in between; credits back to 0). 0 geometry findings on the title.
- New: one swipe on BLAST picks the next species (5 of 6 tries). The swipe back returned in only 1 of 5.
- **The context slot swaps under the thumb.** BLAST and ENTER / HIJACK share one place. Next to any stopped traffic car the slot reads HIJACK SEDAN or HIJACK COMPACT (`MED_play_started.jpg`, `LOW_snake_swipe_pop.jpg`). A finger meant for BLAST seated the hero in a car in 3 of 6 snake runs; in the other 3, BLAST had turned into ENTER before the first throw.
- Touch driving is no better: LOW sedan 156 m in 40 s (about 3.9 m/s; W138 4.6 m/s), frames at 0 to 28 km/h; MED 49 m in 40 s, 0 to 8 km/h (`MED_drive_02.jpg`, `MED_drive_05.jpg`).
- Still 13 on-foot controls, and ORACLE lines still sit over the FLY chip (`LOW_snake_out_sp_shock.jpg`).

Top 3 gaps:
1. The HUD is crowded, and the shared BLAST / ENTER slot changes meaning under a moving thumb.
2. Driving by touch is slow and fiddly: stalls, BACKING OUT, no steer or lane assist.
3. Menus press on touch-down, and button labels are English in every language.

To raise it by 2: give BLAST its own place (or lock the slot while a finger is down), cut the on-foot cluster to 8 or fewer, add a subtitle lane that never covers a control, add Asphalt-style touch assists, and make menus act on release.

## 4. Combat: 6 (W138 5)
Evidence:
- **The damage cap holds in play.** LOW, all 79 foes, and MED, 11 foes: the worst loss in any 2 game seconds was at most 40 for every foe. The big monsters still hurt over a fight (leviathan 343 to 402 hp over about 41 game s, broodmother 156 to 173 hp, storm drake 96 to 215 hp, air gunship 136 to 172 hp), but never in a burst.
- **Pouncer: dropped 2 of 2** (0.8 s and 1.4 s). It backs off to its ring and stays in front of the gun.
- LOW: **66 of 79 dropped** in 12 s (W138: 63), 0 script errors. merc_shotgun now drops (0.4 s). MED: 9 of 11 (the bulwark and the air gunship stay up, as in W138).
- 13 alive after 12 s on LOW: the 6 verb bosses (overseer, smelter, bulwark, hound, skimmer, phasewright), mech colossus, air gunship, hive warden, deep kraken and 3 water species spawned under a street (sea leviathan, reef lurker, kraken arm), which is the probe's spawn spot.
- The bulwark lost 387 to 497 hp in 12 s, so it still needs about a minute of standing fire. The verb bosses still move 1 to 2 m (the skimmer and phasewright 23 to 32 m).
- Snake blasts work by finger, but in a fight their bursts are mostly a dome effect, and the BLAST slot is lost to ENTER near traffic.

Top 3 gaps:
1. Shallow enemy behaviour: most foes move 0 to 4 m in a fight. No cover, no flanking.
2. Bosses are slow and static: about 60 s of fire for the bulwark, 4 verb bosses that hardly move.
3. No hit reactions or stagger, and snake hits have no hit-stop.

To raise it by 2: weak points and stagger windows on every verb boss, hit reactions, cover and flank AI for the mid tier, and snake hits that land with weight.

## 5. Vehicles: 5 (W138 5)
Evidence:
- **24 of 28 rides seated** over three processes, plus the river skiff in 3 of 3 (LOW 70 km/h, MED 86 km/h, 150 m, still seated: `LOW_skiff_1.jpg`, `MED_skiff_2.jpg`). W138: 30 of 32.
  - LOW, the W138 run 1 order: 8 of 8 (W138 lost the 7th and 8th there). Heat only reached 0.6 by itself in this run, so the W138 heli-raises-heat case did not come up.
  - LOW, heat held at 2.5: 10 of 12. **Each car was there and unmoved when the hero arrived.** The scooter (no ENTER offered, heat 3.9) and the sport (ENTER pressed, nothing happened, heat 5.0) failed at 1.0 to 1.5 m.
  - MED, heat held at 2.5: 6 of 8. On the skiff ride **ENTER took a stopped VAEL PATROL interceptor** 3.2 m short of the skiff. On the next ride the van was gone while the hero still sat in that interceptor.
- The kept-car fix works in every case tried (27 of 28 cars there at arrival; the one loss followed the interceptor). The ENTER fix covers moving patrols only.
- Chase cameras: tank and bike 0 blocked samples of 28. Blocks seen elsewhere: van 11 of 28, quad 3 to 7, rover 7, sedan 4, heli 3, all under heat with patrol cars round the hero.
- Unchanged: the tank sits at 0 km/h in its frames, the bike ends at 0 km/h with BACKING OUT on MED.
- The w139-vehicles checker notes `test_w137_vehicles_b` #17 fails 4 of 21 runs on the new code (0 of 10 on the old). Not settled.

Top 3 gaps:
1. ENTER under heat: a stopped roadblock car is still taken over the vehicle the hero walks to, and ENTER fails in about 1 of 6 rides at 4 to 5 stars.
2. Handling and framing: stalls at 0 km/h, a tank that does not move by touch in 7 s, a small tank in frame, camera blocks under heat.
3. Models and physics read as toys.

To raise it by 2: ENTER prefers the car the hero walks or looks to over any police car, moving or not; a CI finger soak of 16 kinds at 2 to 5 stars; per-class chase framing; touch assists; real vehicle models.

## 6. World: 5 (W138 5)
Evidence:
- Flights at 150 and 400 m over the city, the highest mountain and the HIGHLINE RIVER at 9 h and 18.3 h ran on LOW and MED; climbs took 13 to 23 s, no hole or pop seen.
- The map opens by finger: 79 places, 18 % charted, ZOOM 1/2/4, CLOSE (`LOW_map_0.jpg`).
- The fall-guard fix (5e57e9bd) holds the hero on the surface he sees while a far chunk's collider is missing. In play: 0 falls in any walk, drive, flight or skiff run.
- Nothing visible changed in the world. Snake gates exist only on the test grounds course, which this probe did not play.

Top 3 gaps:
1. Density and landmarks: repeated boxes, few handcrafted places outside the city.
2. One open building at a time; far floors are empty.
3. Water and nature read poorly from the air.

To raise it by 2: 10 to 15 handcrafted landmarks, a varied skyline, readable rivers and waterfalls, and forest edges, inside budget.

## 7. Missions: 4 (W138 4)
Evidence:
- PLAY, PAUSE, ABORT, CONTINUE and NEW GAME by finger keep and reset the save as in W138 (credits 4321 kept by CONTINUE, 0 after NEW GAME twice).
- Content seen in play is unchanged: "CONTRACT ELIMINATE OFFICER", "COURIER RUN", "HACK NODE", "RUN DOWN TARGET", "QUANTUM CORES 0/6", "RESCUE", "BLACK MARKET DROP".
- New: SNAKE GATES on the test grounds course with PAR and medals (w139-snakes). This is a practice course, not story content, and was not played here.
- Still no authored set pieces, cutscenes or voice. The chapter 3 escort timeout is still unexplained.

Top 3 gaps:
1. Generic procedural content, no scripted set pieces, no voice.
2. Thin rewards, no reveal of what a chapter unlocks.
3. Open progression bugs.

To raise it by 2: author a first 10 minutes with 3 set-piece story missions (chase, defend, boss) with staging, voice lines and a reward reveal.

## 8. Audio: 4 (W138 4)
Evidence:
- Not heard: dummy driver.
- New: 17 synthesised snake files (hiss in 3 variants, strike, unthread, a throw and a burst per species), with a 4-voice cap (w139-snakes, checker's count). FROST no longer borrows the shield sound.
- My probe's hiss counter read 0. That is not proof of a fault (dummy driver, not every species thrown with sound on), but it is not a confirmation either.
- Everything is still synthesised; there is no voice-over.

Top 3 gaps:
1. Sample quality: synthesised, not recorded and layered.
2. No voice acting.
3. Nothing verified by ear or on a phone.

To raise it by 2: replace the 30 most-heard sounds with recorded CC0 layers, VO for ORACLE and the story missions, and a listening pass on a real phone with a mix sheet.

## 9. Stability: 6 (W138 6)
Evidence:
- CI on 5e57e9bd: all 8 Godot shards, the screenshot and visual checks, and android are green. It took two CI rounds (a building test, then the far-chunk drop).
- 15 processes and about 80 minutes of finger play: **0 SCRIPT ERRORs**, and no "carve" error. The only log errors were the audio fallback and engine teardown leaks at exit.
- Static memory 579 to 609 MB, flat.
- Orphans 0 to 18, but **126 after the full LOW foes phase**, as in W137 and W138 (not addressed).
- Perf gate (w139 logs): LOW 96 to 98 of 100 draws, MED 278153 of 280000 triangles, all PASS. Snake CPU is about 1.3 times the old body and misses its 0.25 ms target.
- Integrator suite: 438 of 446 PASS, 5 flaky, `full_quick` and `integration` still time out locally. `test_w137_vehicles_b` #17 is intermittent (4 of 21).
- In-play state faults remain: ENTER under heat, the BLAST / ENTER slot swap.

Top 3 gaps:
1. No long-session proof: soak and integration tests time out locally, and there is no on-device FPS, thermal or memory data.
2. State faults that only show in play: ENTER under heat, orphans after long fights.
3. A growing flaky list (5 flaky tests, one new vehicle flake).

To raise it by 2: get `full_quick`, `integration` and the soaks passing within their limits, add the heat-on multi-vehicle finger soak and an orphan check after 80 fights, and run real-device FPS and thermal checks on each APK.

## 10. Store-readiness: 4 (W138 4)
Evidence:
- Unchanged from W138: version 1.0.0, a privacy page in ABOUT, the game's own splash (`boot_splash.jpg`), NEW GAME starts clean, VIBRATE the only permission.
- Still open: no hosted privacy URL, blank publisher fields, no store-size screenshots or trailer, a placeholder feature graphic, the AAB base over 200 MB, an unpinned target SDK, no real-device QA, English touch labels in every language.
- Wave 139 added nothing here, and a reviewer would now also meet the BLAST / ENTER slot swap.

Top 3 gaps:
1. Legal and listing: hosted policy, publisher details, screenshots, key art, trailer.
2. Release plumbing: AAB size, target SDK, signed build, device matrix.
3. Polish a reviewer notices: English labels, a crowded HUD, the slot swap.

To raise it by 2: host the policy and fill the publisher fields, build the asset pack split, pin the SDK and sign, capture 8 screenshots and commission key art, localise the labels, and run a closed test on 3 or more phones.

---

## Lowest areas
1. Animation / feel: 3
2. Visuals, Missions, Audio and Store-readiness: 4 each

Two short fixes before the art pass, because they show in play:
- ENTER must prefer the vehicle the hero walks or looks to over any police car, stopped or moving, and must not fail at 4 to 5 stars;
- BLAST needs a place of its own, or the context slot must not change while a finger is on it.
