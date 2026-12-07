# Wave 140 score (main dec1fb9f, CI green)

Scorer: independent reviewer, touch only. The method and strictness are the same as `docs/sprint/score_w139.md`. Calibration: the owner rated wave 135 at 4/10, and the bar is AAA open-world mobile (Genshin Impact, GTA San Andreas / Vice City mobile, Honkai Star Rail, Asphalt 9 for cars). Scores are strict and use whole numbers. The overall score is the mean of the 10 areas.

## How it was played
- The real main scene (`Game.force_touch`) was played by fingers only, through the wave 136 critic probe (`godot/tests/dev_w136_critic.gd`), at **844x390**.
  - It ran from a temporary hardlinked copy of `godot/` outside the repository, imported fresh. The copy was deleted afterwards and nothing from it was committed.
  - A temporary probe on top of it (`dev_w140s_score.gd`) printed diagnostic lines that change nothing in play:
    - hit-stop episodes (`Engine.time_scale` held down: frames and real ms);
    - the foe's hit kick (`AlienCreature.kick`, w140-animation);
    - BLAST and ENTER positions when the hero reached a vehicle;
    - chase-camera ray blocks;
    - vehicle speed from `Vehicle.speed`.
  - As in W139, `C_HEAT` held the police heat at 2.5 at the start of each ride, with near and road traffic on.
  - A second temporary probe (`dev_w140s_touch.gd`) drove the game by real `InputEventScreenTouch` (`tests/touch_audit_lib.gd`):
    - the title, EXTRAS > ABOUT > PRIVACY POLICY, and PLAY;
    - the snake kit: five flicks up and back down on BLAST, then a tap throw of each of the six species;
    - BLAST and ENTER beside a stopped sedan;
    - PAUSE, pause EXTRAS, ABORT TO MENU, CONTINUE, and NEW GAME twice from the title's EXTRAS.
- Every run used the Vulkan Mobile renderer on lavapipe under xvfb, with `flock /tmp/w137_godot.lock`. There were 12 processes, counting a smoke run, a probe-fix rerun of the touch kit and two vehicle reruns. That came to about 2 h 40 min of play.
- **LOW**:
  - walk, a 40 s sedan drive, flights over the city, mountain and river at 150 and 400 m, at 9 h and 18.3 h, and the map;
  - **all 79 foes**, in one process with no timeout;
  - vehicles, 26 rides:
    - the W138 order with no heat set: sedan, sport, bike, heli, tank, skiff, van, quad, plus the river skiff;
    - **heat held at 2.5** at the start of each ride, 12 rides: van, quad, tank, bike, scooter, rover, apc, sedan, sport, heli, quad, van;
    - a 6-ride speed rerun with no heat: sedan, sport, bike, tank, van, quad;
  - menus, saves and the snake kit (three processes).
- **MED**:
  - walk, drive, flight at 9 h and 18.3 h, and the map;
  - the same 11 foes as W139;
  - 8 vehicle rides **with heat at 2.5**, plus the river skiff;
  - menus, saves and the snake kit.
- Speeds in the first LOW vehicle runs read 0 km/h because of a probe fault (it read `velocity` instead of `Vehicle.speed`). The speed numbers below come from the two reruns. The "top 0 m/s" in the critic's drive line is the same probe fault; the sedan moved 49 m (LOW) and 53 m (MED).
- Frames are in `docs/sprint/score_w140/`. Single frames are named `<TIER>_<phase>.jpg`, `LOW_heat_*` are the heat-2.5 rides, and `sheet_*.jpg` are contact sheets.
- Audio could not be heard: the run fell back to the dummy driver.
- Code evidence comes from `docs/sprint/progress/w140-visuals.md`, `w140-animation.md`, `w140-controls.md`, `w140-store.md` and `w140-integrator.md`.

## Checks of the wave 140 changes in play

| Change | In play at 844x390 | Verdict |
|---|---|---|
| BLAST and ENTER are two buttons (W139: one shared slot, a finger meant for BLAST seated the hero in 3 of 6 snake runs) | In every vehicle ride and every snake run, BLAST stayed at (1069, 470) and ENTER came up at (1384, 220), **218 phone px apart**.<br>Beside a stopped sedan, a tap on BLAST threw 1 snake and seated nobody in 3 of 3 runs (LOW twice, MED once). The tap throw worked for 18 of 18 throws. | FIXED |
| ENTER takes the car he aims for | Over 34 vehicle rides in 4 processes, **34 of 34 seated** in the vehicle walked to. That includes 12 of 12 at LOW heat 2.5 (heat rose to 3.6 by itself) and 8 of 8 at MED heat 2.5. W139: 24 of 28.<br>But in the snake probe, with a sedan spawned 2.6 m in front of him beside traffic, **ENTER seated him in another vehicle in 3 of 3 runs** (`Car_suv`, `Car_van2`, `Car_delivery`). The prompt under him named that other vehicle ("HIJACK VAN", "HIJACK SUV": `sheet_LOW_play_snakes.jpg`). | FIXED for the vehicle walked to; near a cluster of traffic the prompt and ENTER still pick a car other than the one in front |
| A flick on BLAST picks the species, a flick down goes back, no flick throws | Five flicks up and five back down by finger in each of three processes:<br>- up: 3 / 5 / 1 of 5 changed the species;<br>- down: 2 / 5 / 0 of 5 went back;<br>- **3 flicks threw a snake** in two of the three processes.<br>MED was worst (1 and 0 of 5). `test_w140_controls.gd` passes, and lavapipe frames are slow (one MED frame takes 0.2 to 1.2 s), so timing may cause part of this. It was still seen by finger in 2 of 3 runs. | NOT RELIABLE in play |
| Foes recoil when hit (`_hit_kick`) | Every roster and alien foe kicked: 0.03 to 0.13 rad (bosses about 0.03, small foes 0.07 to 0.13).<br>**All `em:*` EnemyManager foes read 0.000** (sentinel, brute, the verb bosses, ...), as do the turret, spore sentry, hive heart and relay pod. The `em:*` foes are most of the city fights. | BUILT for roster / alien foes only |
| Hit-stop on heavy and snake hits | LOW foes phase: **118 hit-stop episodes**, 115 of them 1 frame long. The gate does not hold on the deep kraken: **73 episodes in 12 s** on that one foe. MED: 4 episodes over 11 foes.<br>LOW drive: one 1-frame stop lasted 10.3 s of real time. That looks like a stream stall that landed during the stop, not the stop itself. | BUILT; spams on the kraken |
| Chase camera rises over low walls | With no heat: **0 or 1 of 28 samples blocked** on each of 14 rides (W139: up to 11 of 28 under heat).<br>At heat 2.5, LOW: sedan, sport and quad 9 to 10 of 28. MED: skiff 12 of 28. The frames show the lens inside glass or a wall (`LOW_heat_veh_sedan_1.jpg`) and inside a neighbouring van (`LOW_heat_veh_bike_2.jpg`). | FIXED at no heat; still blocked among patrol cars |
| Tank and bike back out of a wall | The tank moves: 33 km/h top, 17 to 21 m in 7 s at LOW and MED (W139: 0 km/h in every frame).<br>The bike reached 48 to 66 km/h. W139: it ended at 0 km/h, BACKING OUT. | FIXED |
| One film look per biome (`ArtDirection`) | City frames are a little warmer and deeper. The builder's before/after sheet shows the desert grade (`docs/sprint/progress/w140-visuals/sheet_LOW_before_after.jpg`). Cars now have glossy paint (`LOW_enter_seated.jpg`). The models, terrain and skyline are unchanged. | BUILT; small effect |
| Privacy link in ABOUT, store assets | PRIVACY POLICY is on ABOUT, 130 x 45.5 px. A finger tap hands the browser `https://pikishor.github.io/QUANTUM_Teleportar/privacy/` (LOW and MED). 8 store screenshots were scripted. The asset pack split was built in the scripts, but no AAB was built. | BUILT; hosting and AAB unproven |

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | Change |
|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 0 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | +1 |
| Controls | 4 | 5 | 5 | 5 | 5 | 0 |
| Combat | 4 | 5 | 5 | 6 | 6 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | +1 |
| World | 5 | 5 | 5 | 5 | 5 | 0 |
| Missions | 3 | 4 | 4 | 4 | 4 | 0 |
| Audio | 3 | 4 | 4 | 4 | 4 | 0 |
| Stability | 6 | 6 | 6 | 6 | 6 | 0 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | +1 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **+0.3** |

Wave 140 closed the two control faults W139 asked to fix first:
- BLAST has its own place;
- the hero gets into the vehicle he walks to, 34 of 34 rides, heat or not.

Tanks and bikes now drive, roster foes recoil and heavy hits stop the frame, and the store work gained a privacy link and screenshots. That lifts Animation / feel, Vehicles and Store-readiness by one each.

Nothing else moves:
- The art pass is a grade, not new models.
- The species flick is not reliable by finger, and in two of three runs a flick threw.
- `em:*` foes still do not react to hits.
- Under heat the chase camera is still blocked in about a third of its samples on some rides.
- Every touch-probe process ended in a heap-corruption abort at quit.

---

## 1. Visuals: 4 (W139 4)
Evidence:
- `sheet_MED_play.jpg`, `MED_walk_0.jpg`: the street is a little warmer and deeper than in W139. Car paint now carries a clear-coat highlight (`LOW_enter_seated.jpg`, `MED_drive_05.jpg`).
- Unchanged: the same toy cars and flat props, the smeared mountains (`LOW_fly_mount_h90_150.jpg`), and the same carpet of equal boxes from 400 m (`LOW_fly_city_h90_400_side.jpg`, `MED_fly_city_h183_400.jpg`).
- At no heat the chase camera no longer ends against a grey slab (`LOW_drive_08.jpg`). Under heat it sits inside glass or another car (`LOW_heat_veh_sedan_1.jpg`, `LOW_heat_veh_bike_2.jpg`).
- Snakes still read as domes and rings at 844x390 (`LOW_snake_out_sp_fire.jpg`, `MED_snake_out_sp_frost.jpg`).

Top 3 gaps:
1. Vehicles and props are low-poly.
2. Terrain, rock and water have no detail at play distance, and the skyline is all one height.
3. The camera still clips walls and cars when traffic is dense.

To raise it by 2: real models for the 10 most-seen vehicles, PBR terrain, rock and water, a varied skyline, and a camera that never sits inside geometry.

## 2. Animation / feel: 4 (W139 3)
Evidence:
- New: roster and alien foes recoil on every hit, 0.03 to 0.13 rad, springing back. Heavy and snake hits hold one frame (118 episodes over 79 foes at LOW). Crashes shake the camera (GameFeel fired "crash" and "explosion" in the vehicle runs).
- Tank and bike sit on springs and back out of walls by themselves. Both now move in every ride.
- Still missing:
  - **`em:*` foes, most of the city fights, have no recoil** (kick 0.000 for every `em:*` id);
  - the hit-stop spams on the deep kraken (73 in 12 s);
  - the hero still shoots in one stiff pose, and there is no mocap.

Top 3 gaps:
1. No mocap: gaits, aiming, entering vehicles and hit reactions are procedural.
2. Hit reactions on only half the roster, and an ungated hit-stop on multi-part bosses.
3. Vehicle body motion is small at phone size.

To raise it by 2: a CC0 mocap set with foot IK, `_hit_kick` and stagger on EnemyManager foes, a hit-stop gate per foe, and a haptics check on a real phone.

## 3. Controls: 5 (W139 5)
Evidence:
- **BLAST and ENTER are apart** (218 phone px) in every frame seen. A tap on BLAST beside a car throws and seats nobody (3 of 3).
- By finger, LOW and MED, everything answered:
  - in play: PLAY, PAUSE, pause EXTRAS, ABORT TO MENU, CONTINUE (credits 4321 kept), and the map (open, ZOOM 1/2/4, CLOSE);
  - on the title's EXTRAS: NEW GAME twice ("TAP AGAIN: ERASE SAVE" in between; credits back to 0), ABOUT and PRIVACY POLICY.
- **Species flicks are unreliable**: up 3 / 5 / 1 of 5, back down 2 / 5 / 0 of 5, and 3 flicks threw a snake in 2 of 3 processes.
- **ENTER beside traffic**: with a sedan 2.6 m in front, ENTER took another vehicle nearby in 3 of 3 runs.
- Touch driving is still slow: the sedan covered 49 to 53 m in 40 s by the critic's stick. Rides peaked at 33 to 66 km/h on the ground.
- Still 13 on-foot controls. ORACLE lines sit over FLY and CROUCH (`LOW_snake_out_sp_fire.jpg`).

Top 3 gaps:
1. The species flick is not dependable by finger, and a flick can throw.
2. The HUD is crowded; subtitles cover controls.
3. Driving by touch is slow, with no steer or lane assist.

To raise it by 2: a flick that never throws and works 5 of 5 at 15 fps, an 8-control on-foot cluster, a subtitle lane, and Asphalt-style touch assists.

## 4. Combat: 6 (W139 6)
Evidence:
- LOW: **66 of 79 dropped** in 12 s (W139 66), 0 script errors.
- The damage cap holds: the worst loss in any 2 game seconds was at most 43 for every foe. Over a fight the big monsters still hurt: air gunship 581 hp over 59 game s, sand leviathan 356, mountain titan 159, broodmother 154.
- 13 alive after 12 s on LOW, as in W139:
  - the 6 verb bosses, mech colossus, air gunship, hive warden and deep kraken;
  - **reef lurker and kraken arm, which took 0 damage** (water species spawned under a street).
- MED: 8 of 11 dropped. **The em:stalker took 0 damage in 12 s while the hero lost 134 hp.** The frame shows nothing to aim at (`MED_foe_em_stalker.jpg`). At LOW it dropped in 1.0 s.
- New impact (recoil and hit-stop) on roster foes; none on `em:*` foes.

Top 3 gaps:
1. Shallow behaviour: most foes move 0 to 5 m in a fight.
2. Slow, static bosses: the bulwark lost only 290 to 442 hp in 12 s.
3. Impact on half the roster only; a stalker that can be invisible to the gun.

To raise it by 2: weak points and stagger on the verb bosses, cover and flank AI, and hit reactions on every foe.

## 5. Vehicles: 6 (W139 5)
Evidence:
- **34 of 34 rides seated** in the vehicle walked to (W139 24 of 28), across 4 processes:
  - LOW, no heat: 8 of 8, then 6 of 6;
  - LOW, heat 2.5: 12 of 12, with heat reaching 3.6;
  - MED, heat 2.5: 8 of 8.
  The river skiff ran 150 m at LOW and MED.
- **The tank drives**: 33 km/h, 17 to 21 m in 7 s (`LOW_veh_tank_2.jpg`, `MED_veh_tank_2.jpg`). The bike reached 48 to 66 km/h.
- Top speeds at no heat: sedan 44, sport 50, quad 58, van 36 km/h. MED heli 103 km/h.
- Chase camera: 0 or 1 of 28 blocked on each of the 14 no-heat rides. Under heat: 9 to 12 of 28 on the LOW sedan, sport and quad and the MED skiff.
- Under heat 2.5, the LOW sport caught fire ("ENGINE ON FIRE") and the hero was on foot within the ride (`LOW_heat_veh_sport_1.jpg`, `_3.jpg`). The MED sport moved 1 m in 7 s. The LOW quad burnt out (`LOW_heat_veh_quad_2.jpg`).

Top 3 gaps:
1. Handling under heat: a sport car that stalls or burns within seconds, and the camera blocked among patrol cars.
2. ENTER near clustered traffic picks a neighbour.
3. Models and physics read as toys.

To raise it by 2: per-class chase framing that ignores traffic bodies, a heat-on finger soak of 16 kinds, touch assists, and real vehicle models.

## 6. World: 5 (W139 5)
Evidence:
- Flights at 150 and 400 m over the city, mountain and river, at 9 h and 18.3 h, ran on LOW and MED. Climbs took 13 to 23 s and no hole was seen.
- The map opens by finger (`LOW_map_0.jpg`).
- The per-biome grade eases as the hero crosses (w140-visuals). The geometry is unchanged.

Top 3 gaps:
1. Repeated boxes; few handcrafted places.
2. One open building at a time.
3. Water and nature read poorly from the air.

To raise it by 2: 10 to 15 handcrafted landmarks, a varied skyline, and readable rivers and forest edges.

## 7. Missions: 4 (W139 4)
Evidence:
- Saves behave: CONTINUE keeps credits 4321, and NEW GAME twice resets them to 0.
- Content seen is unchanged: "CONTRACT COURIER RUN", "HACK NODE", "RUN DOWN TARGET", "ELIMINATE OFFICER", "QUANTUM CORES 0/6". Wave 140 added no mission content.

Top 3 gaps:
1. Generic procedural content, no set pieces, no voice.
2. Thin rewards.
3. Open progression bugs.

To raise it by 2: author a first 10 minutes with 3 staged story missions and a reward reveal.

## 8. Audio: 4 (W139 4)
Evidence:
- Not heard: dummy driver. Wave 140 added no sound work. Crash events now drive camera shake and haptics.

Top 3 gaps:
1. Synthesised samples.
2. No voice acting.
3. Nothing verified on a phone.

To raise it by 2: recorded CC0 layers for the 30 most-heard sounds, VO for ORACLE, and a listening pass on a phone.

## 9. Stability: 6 (W139 6)
Evidence:
- CI on dec1fb9f: 8 of 8 Godot shards, the screenshot and visual checks, and android are green. It took one CI round.
- **Every touch-probe process (3 of 3) ended with "corrupted size vs. prev_size in fastbins", Aborted, exit 134, right after RESULT: PASS.** Each of those runs played a CONTINUE / NEW GAME session; the score-probe processes quit cleanly. W139 reported only teardown leaks.
- 0 game script errors. The one SCRIPT ERROR (MED) was the probe touching a parked car freed by traffic under heat 2.5, and it did not repeat in the rerun.
- Static memory 579 to 610 MB, flat. Video 247 to 347 MB.
- Orphans: **126 after the LOW foes phase**, as in W137 to W139.
- Integrator: 437 of 450 PASS, **9 flaky** (W139 5), 4 fail (integration time-out, anim_w128 and energy_weapons_w134 known flakes, and tankmis_w129_b, which also fails on old code).

Top 3 gaps:
1. A heap corruption at quit after save / load sessions.
2. No long-session or on-device proof; orphans after long fights.
3. A growing flaky list (9).

To raise it by 2: find the quit abort (ASan build of the touch-audit path), get `integration` and the soaks passing, add an orphan check after 80 fights, and record on-device FPS and thermals.

## 10. Store-readiness: 5 (W139 4)
Evidence:
- New:
  - a PRIVACY POLICY button on every ABOUT page, which hands the browser the hosted address by finger (`LOW_menu_about.jpg`);
  - a privacy page built from `docs/PRIVACY_POLICY.md`;
  - a store screenshot script (8 of 8 frames at 1920x1080 pass the visual check);
  - asset-pack tooling that puts the game data in install-time packs (plan: 496.7 MB over 4 packs).
- Still open:
  - hosting must be switched on by the owner;
  - the publisher fields are blank;
  - **no AAB was built**, so the pack split is unproven;
  - no trailer or key art, no real-device QA, and English touch labels in every language.

Top 3 gaps:
1. An unproven release build: no AAB, no signed build, no device matrix.
2. The listing is incomplete: publisher details, key art, trailer.
3. Polish a reviewer notices: English labels, a crowded HUD.

To raise it by 2: build and sign a real AAB with the packs, fill the publisher fields and switch hosting on, commission key art, localise labels, and run a closed test on 3 or more phones.

---

## Lowest areas
1. Visuals, Animation / feel, Missions and Audio: 4 each.

Top 3 weaknesses seen in play this wave:
1. **Species flick by finger**: unreliable (as low as 1 of 5 up and 0 of 5 back on MED), and in 2 of 3 runs a flick threw a snake.
2. **Impact on only half the roster**: `em:*` foes neither recoil nor react; the hit-stop spams on the deep kraken (73 in 12 s); the em:stalker can be impossible to hit (MED).
3. **Under heat and traffic**: the chase camera blocked in 9 to 12 of 28 samples, sport cars that stall or burn within seconds, ENTER beside a traffic cluster taking a neighbour (3 of 3). Separately, the game aborts with heap corruption at quit after a save / load session.
