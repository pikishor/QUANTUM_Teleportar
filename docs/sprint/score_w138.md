# Wave 138 score (main c11578dc, CI green)

Scorer: independent reviewer, touch only. The method and strictness are the same as `docs/sprint/score_w137.md`. Calibration: the owner rated wave 135 at 4/10, and the bar is AAA open-world mobile (Genshin Impact, GTA San Andreas / Vice City mobile, Honkai Star Rail, Asphalt 9 for cars). Scores are strict and use whole numbers. The overall score is the mean of the 10 areas.

## How it was played
- The real main scene (`Game.force_touch`) was played by fingers only, through the wave 136 critic probe (`godot/tests/dev_w136_critic.gd` on top of `dev_w135_critic.gd`, fingers from `tests/w116_fingers.gd`).
  - It ran from a temporary copy of `godot/` outside the repository. The only change to play was the viewport: **844x390** instead of 1200x540.
  - The copy also printed diagnostic lines (they change nothing in play):
    - for each vehicle, whether it was still there when the hero reached it;
    - which vehicle ENTER took;
    - whether anything blocked the line from the chase camera to the vehicle;
    - for the skiff, the water line and whether the hero was still seated;
    - for each foe, the most health the hero lost in any 2 s.
  - A second temporary probe drove the title, PAUSE, ABORT, CONTINUE, NEW GAME, ABOUT and OPTIONS by real `InputEventScreenTouch` taps, through `tests/touch_audit_lib.gd`.
  - The boot splash was captured from the X screen while the game started.
  - The copy was deleted afterwards and nothing from it was committed.
- Every run used the Vulkan Mobile renderer on lavapipe under xvfb, with `flock /tmp/w137_godot.lock`. There were 16 processes and about 100 minutes of play.
- **LOW**:
  - walk, a 20 s drive in a sedan, and flights over the city, mountain and river at 150 and 400 m, at 9 h and 18.3 h;
  - the map;
  - **all 79 foes**, in one process with no timeout;
  - the bulwark alone for up to 100 s, and a second pass on the big monsters, run once as normal and once with city events paused;
  - vehicles, 16 rides over two processes:
    - sedan, sport, bike, heli, tank, skiff, van and quad;
    - then, in a fresh process, van, quad, tank, bike, scooter, rover, apc and sedan;
  - the river skiff in a fresh process;
  - menus and saves.
- **MED**:
  - walk, drive, flight at 18.3 h and the map;
  - 11 foes: pouncer, bulwark, broodmother, sand leviathan, air gunship, storm drake and five others;
  - 8 vehicle rides plus the river skiff in one process (9 vehicles);
  - the river skiff alone, and the bulwark alone;
  - menus and saves.
- Frames are in `docs/sprint/score_w138/`. Single 844x390 frames are named `<TIER>_<phase>.jpg`, and `sheet_*.jpg` are contact sheets.
- Audio could not be heard: the headless run fell back to the dummy driver.
- Vibration could not be felt: there is no device, and the desktop reports no touchscreen, so the final engine call is skipped. What could be checked is that the game issues the buzz.
- Code evidence comes from the wave 138 logs: `docs/sprint/progress/w138-vehicles.md`, `w138-store.md` and `w138-integrator.md`.

## Checks of the wave 138 fixes in play

| Fix | In play at 844x390 | Verdict |
|---|---|---|
| The vehicle you walk to stays there, 3rd and later too (W137: the 3rd vehicle vanished in 4 of 4 processes) | **30 of 32 rides seated** over four processes. Each vehicle was still there, visible and active when the hero arrived, and had moved 0 to 3 m.<br>- LOW run 2 (8 kinds) and MED (8 kinds plus the river skiff as the 9th): every one seated.<br>- LOW run 1: the first 6 were fine. The **7th (van) was pooled before the hero reached it** (`LOW_veh_van_7th_vanished.jpg`). On the **8th (quad), ENTER took a passing vael_patrol** while the quad stood 17 m away (`LOW_veh_quad_8th_patrol.jpg`). This came after a heli flight raised the heat to 2 stars ("SPOTTED PATROL CARS").<br>The probe's `_fixed_n += 1` set-up over-fills the cap, as the w138 checker noted. | FIXED up to the 6th; the failure moves from the 3rd to the 7th and 8th under police heat |
| Skiff floats and moves (W137: LOW 0 m, 1.9 m under the water; MED not seated) | River skiff:<br>- **LOW**: seated at the water line (13.82 m, water 13.82), 150 m driven, still seated, not swimming. 70 km/h on the river (`LOW_skiff_1.jpg`).<br>- **MED**: the same twice, at 86 km/h (`MED_skiff_2.jpg`), including as the 9th vehicle of a session.<br>- It runs up the bank and on across the grass (`LOW_skiff_3.jpg`).<br>- In LOW run 1 the river skiff, the 9th vehicle there, was "not seated". That session had already failed on the 7th and 8th. | FIXED |
| Tank and bike chase cameras clear of buildings | Sight line from the lens to the vehicle: **blocked 0 of 28 samples** for every tank (3) and bike (3) ride, LOW and MED. The only block seen in all 16 kinds was the quad, 2 of 28.<br>The tank view now shows the street, but the tank still sits small at the bottom edge and stands at 0 km/h in the frames (`LOW_veh_tank_2.jpg`, `MED_veh_tank_2.jpg`).<br>The LOW bike backs off a wall and reaches 59 km/h (`sheet_LOW_tank_bike.jpg`). On MED the bike ends at 0 km/h with ENGINE DAMAGED next to a car (`MED_veh_bike_3.jpg`).<br>New: one sedan frame has the camera inside an untextured grey space (`LOW_drive_02.jpg`). | FIXED (blocking); framing still weak |
| The bulwark can be shot down (W137: 0 damage) | Carbine by swipe and FIRE: **LOW dropped in 60.8 s, MED in 54.4 s**. In the 12 s foe pass it lost 539 to 604 hp.<br>The boss bar reads "SHIELD 79% SHOOT IT DOWN OR COLLAPSE". ORACLE says "Shots wear the Bulwark's shield down, COLLAPSE" (`LOW_foe_em_bulwark.jpg`, `MED_foe_em_bulwark.jpg`). | FIXED |
| Monster damage is fair (W137: 300 to 575 hp in a few seconds) | The cap works: 500 to 550 hp of creature damage was cut per pass. But the hero still lost these amounts in his **worst 2 s** (the cap is 40):<br>- sand leviathan **148 to 154 hp**;<br>- mountain titan 137 to 140;<br>- broodmother 90 to 129;<br>- storm drake 54 to 100;<br>- air gunship 49 to 92.<br>Pausing the city events changed nothing (154, 140, 104, 100, 59). Totals: leviathan 360 to 373 hp in 6.4 to 7.6 s; gunship 170 to 435 hp in 12 s. The extra damage comes from a path that the test, with the human foes paused, does not see. It was not traced. | NOT FIXED in play (better than W137, still 2.5 to 4 times the cap) |
| NEW GAME resets unlocks and DEPOT | Four real story missions finished (as in score_w137): sector 2, unlocked 3, DEPOT open. Then owned DEPOT, 4321 credits and 6 extra weapons, saved. **CONTINUE by finger keeps all of it.**<br>Then EXTRAS, NEW GAME and NEW GAME again ("TAP AGAIN: ERASE SAVE" in between), all by finger:<br>- unlocked 1;<br>- DEPOT closed;<br>- safehouses [];<br>- the 7 starter weapons only;<br>- credits 0, sector 0;<br>- `save.cfg.old` kept.<br>LOW and MED (`LOW_newgame_started.jpg`, `MED_newgame_started.jpg`). | FIXED |
| Version 1.0.0 | `config/version="1.0.0"` in the project. Both presets: 1.0.0, code 10000. EXTRAS > ABOUT by finger, first page: "VERSION 1.0.0" (`LOW_menu_about.jpg`) | FIXED |
| Vibration works | VIBRATE is the only permission.<br>In play, a finger on JUMP issues an 18 ms buzz. The PAUSE tap issues a 45 ms buzz.<br>OPTIONS > CONTROLS > VIBRATION by finger: off means no buzz; on means a 30 ms buzz again (`LOW_menu_options_controls.jpg`).<br>Not felt on a phone. | WORKS in code and settings; unproven on a device |
| Privacy page and splash | ABOUT, page 4 and 5 of 17: PRIVACY POLICY, from WHAT WE COLLECT to CHANGES, reached by NEXT taps. Phone BACK closes it. The text is tiny at 844x390, over a busy backdrop (`LOW_menu_about_p4.jpg`).<br>Boot: the game's symbol on dark blue for about 10 s on lavapipe, then "QUANTUM TELEPORTAR LOADING BUILDING THE CITY" (`boot_splash.jpg`, `boot_loading.jpg`). No engine logo.<br>`docs/PRIVACY_POLICY.md` is final, but there is no hosted URL (`PRIVACY_URL` is empty) and the publisher fields are blank. | FIXED in the game; hosting still open |

## Scores

| Area | W136 | W137 | W138 | Change |
|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 0 |
| Animation / feel | 3 | 3 | 3 | 0 |
| Controls | 4 | 5 | 5 | 0 |
| Combat | 4 | 5 | 5 | 0 |
| Vehicles | 4 | 4 | 5 | +1 |
| World | 5 | 5 | 5 | 0 |
| Missions | 3 | 4 | 4 | 0 |
| Audio | 3 | 4 | 4 | 0 |
| Stability | 6 | 6 | 6 | 0 |
| Store-readiness | 2 | 3 | 4 | +1 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **+0.2** |

Wave 138 closed most of what score_w137 found in play:
- vehicles you walk to stay there;
- the skiff floats;
- the chase camera has a clear line to the vehicle;
- the bulwark falls to plain fire;
- NEW GAME starts clean;
- the build carries 1.0.0, a privacy page and its own splash.

That lifts Vehicles and Store-readiness by one point each. It does not lift more, for three reasons:
- Monster damage still spikes to 2.5 to 4 times its new cap in play.
- The vehicle fault returns in a long session under police heat.
- Like wave 137, this wave removed faults. Look, animation, sound and authored content are unchanged, and those keep six areas at 3 to 5.

---

## 1. Visuals: 4 (W137 4)
Evidence:
- `sheet_LOW_play.jpg`, `LOW_walk_look0.jpg`, `MED_walk_look0.jpg`: the neon street still reads well. LOW is still soft; there is no upscaler or sharpening on Mobile.
- `LOW_veh_sedan_2.jpg`, `MED_drive_02.jpg`: the cars are the same smooth toys with flat paint.
- `LOW_drive_02.jpg`: new in this score. The sedan camera ends inside a flat grey space with untextured blocks. `LOW_drive_03.jpg`: a bright cyan bar crosses the frame.
- `LOW_fly_mount_h90_150.jpg`, `MED_fly_mount_h183_150.jpg`: the mountains up close are still smeared white and brown.
- `LOW_fly_city_h90_400_side.jpg`, `MED_fly_city_h183_400_side.jpg`: from 400 m the city is still a carpet of boxes of one height.
- `LOW_skiff_1.jpg`, `MED_skiff_2.jpg`: the river reads at boat height, flat and green.
- `boot_splash.jpg`: the new splash is clean and on brand.

Top 3 gaps:
1. Vehicles and props are low-poly with flat materials. The cars look like toys.
2. Terrain, mountains and water have no surface detail at play distance. The skyline is all one height.
3. LOW is soft and the lighting is flat. There are camera clipping frames into untextured space (`LOW_drive_02.jpg`).

To raise it by 2: the wave 139 art pass.
- One lighting and post rig, with CAS sharpening on Mobile.
- Scanned PBR on terrain, rock and water.
- Real CC0 models for the 10 most-seen vehicles.
- A height-varied skyline.
- A camera rule that never shows collision proxies.

## 2. Animation / feel: 3 (W137 3)
Evidence:
- Haptics now fire in play: the touch buttons issue an 18 ms tick and the menu taps 45 ms, and the VIBRATION toggle silences them. None of this was felt; there is no device.
- All motion is still procedural springs with no mocap. In `sheet_LOW_foes.jpg` the hero shoots in one stiff pose, with no aim offset.
- `LOW_veh_tank_2.jpg` and `MED_veh_tank_2.jpg`: the tank stands at 0 km/h. `MED_veh_bike_3.jpg`: the bike stops dead against a car with ENGINE DAMAGED, and there is no crash response.

Top 3 gaps:
1. There is no mocap. Gaits, aiming, reloading, entering and exiting vehicles, and hit reactions are all procedural.
2. Impact is thin: foes do not stagger, and the haptics are unproven on a device.
3. Vehicles lack weight: no suspension pitch, roll or body lean.

To raise it by 2: the wave 140 plan. A CC0 mocap set in blend trees with foot IK. Hit-stop and stagger. Vehicle body motion. A haptics check on a real phone.

## 3. Controls: 5 (W137 5)
Evidence:
- These all worked by finger on LOW and MED: stick, swipes, FIRE, ENTER, EXIT, GAS, UP, FLY, the minimap, ZOOM 1/2/4, CLOSE, PAUSE, EXTRAS, ABORT TO MENU, CONTINUE, NEW GAME twice, ABOUT and NEXT, phone BACK, and OPTIONS > CONTROLS > VIBRATION.
- 0 geometry findings on the title, EXTRAS, ABOUT and OPTIONS CONTROLS, LOW and MED.
- Touch driving is better than W137:
  - LOW sedan: 92 m in 20 s, peaking at 71 km/h (W137: 85 m at 4 to 15 km/h).
  - MED: 70 m.
  - The LOW bike now backs off a wall by itself (BACKING OUT).
  - The MED bike still ends at 0 km/h against a car.
- Still 13 on-foot controls (`LOW_walk_0.jpg`). ORACLE subtitles still sit over the FLY chip (`LOW_foe_em_bulwark.jpg`, `MED_foe_em_bulwark.jpg`).
- Menus still act on finger DOWN.

Top 3 gaps:
1. The HUD is crowded: 13 controls on foot, and subtitles over the chips.
2. Driving by touch is still fiddly: stalls at 0 km/h, ENGINE DAMAGED stops, no lane or steer assist.
3. Menus press on touch-down with no slide-off cancel, and button labels are English in every language.

To raise it by 2:
- Cut the on-foot cluster to 8 or fewer, with context buttons.
- Add a subtitle lane that never covers a control.
- Add Asphalt-style touch assists: auto-throttle, lane hold, kerb and wall recovery.
- Make menus act on release.

## 4. Combat: 5 (W137 5)
Evidence:
- LOW, all 79 foes, carbine by swipe and FIRE: **63 dropped** (W137: 66), with 0 script errors.
- MED, 11 foes: 9 dropped.
- **Bulwark: FIXED.** LOW 60.8 s and MED 54.4 s to kill. In 12 s it loses 539 to 604 hp. The bar and ORACLE give the rule.
- **Pouncer:** dropped in 0.4 to 0.6 s in 2 of 4 runs. In the other 2 it leapt 17 to 18 m away and survived 12 s at 35 to 52 hp, and in one of those the hero lost 73 hp. In W137 it dropped in both runs, so it is less reliable.
- **Monster damage is still not fair in play.** The worst 2 s losses were 148 to 154 hp (leviathan), 137 to 140 (titan) and 90 to 129 (broodmother), against a cap of 40. This held with city events paused. The cap does cut 500 or more hp per pass, so it is better than W137's 300 to 575 hp in a few seconds, but a hero at normal health (100) still dies inside 2 s to a leviathan.
- Big monsters now show rule lines ("SHOOT THE GLOWING MAW", "DODGE THE LIGHTNING RINGS", "KEEP MOVING DODGE THE SPORES"): `sheet_LOW_foes.jpg`.
- 16 alive after 12 s on LOW:
  - 7 verb bosses (warden, overseer, smelter, bulwark, hound, skimmer, phasewright);
  - 4 big bosses with 1600 to 2000 hp;
  - merc_shotgun at 16 hp;
  - the pouncer;
  - 3 water species spawned under a street. These come from the probe's spawn spot.

Top 3 gaps:
1. Damage spikes: big monsters still deal 2.5 to 4 times the per-2 s cap through a path the test does not cover.
2. Shallow enemy behaviour: most foes move 0 to 4 m in a fight. There is no cover or flanking. The pouncer's leap now makes it a coin flip.
3. Bosses are slow and static: the bulwark takes about 60 s of standing fire, and the verb bosses move 2 m.

To raise it by 2:
- Route every hero damage source (blasts, projectiles, contact) through one damage-per-second limit, and add a finger soak test with city events live.
- Weak-point markers and stagger windows on every verb boss.
- Hit reactions.
- Cover and flank AI for the mid tier.

## 5. Vehicles: 5 (W137 4)
Evidence:
- **30 of 32 rides by finger seated**, across 16 kinds (sedan, sport, bike, scooter, quad, van, rover, heli, tank, apc, and the skiff on the street and on the river):
  - LOW run 2: 8 of 8.
  - MED: 8 of 8 plus the river skiff as the 9th.
  - W137: the 3rd vehicle vanished in 4 of 4 processes.
- The failure is not gone. LOW run 1, after a heli flight at 2 stars:
  - the 7th vehicle was pooled under the hero;
  - on the 8th, ENTER took a passing vael_patrol.
  - These are the same two faults as W137, now further into the session.
- **Skiff:** floats at the water line and drives 150 m on LOW and MED (70 to 86 km/h), still seated, hero not swimming.
- **Cameras:** 0 blocked sight lines for every tank and bike. But:
  - the tank sits small at the bottom edge of the frame;
  - the sedan camera once ended in untextured space (`LOW_drive_02.jpg`).
- Code: all 6 vehicle rows FIXED with fail-first tests (w138-vehicles).
- The w138 checker notes that `test_controls_w118` fails 3 of 24 runs (ENTER took a bus or a sedan beside the plane). It is not settled whether this is new.

Top 3 gaps:
1. ENTER and vehicle life still break in a long session under heat: a pooled 7th car, and a patrol taken instead of the quad.
2. Handling and framing: 0 km/h stalls and ENGINE DAMAGED stops, a small tank in frame, camera clipping.
3. Models and physics read as toys. Traffic and police are simple.

To raise it by 2:
- A CI finger soak that enters all 16 kinds in one session with police heat on, on LOW and MED.
- ENTER must never take a moving AI vehicle over the one the hero walked to.
- Per-class chase framing (the tank in the lower third, not on the edge).
- Touch handling assists.
- Real vehicle models.

## 6. World: 5 (W137 5)
Evidence:
- Flights at 150 and 400 m over the city, the highest mountain and the HIGHLINE RIVER at 9 h and 18.3 h ran smoothly on LOW and MED. All climbs took 13 to 23 s, and no hole or pop was seen (`sheet_LOW_play.jpg`, `sheet_MED_play.jpg`).
- The map opens by finger: 79 places, 18 % charted (`LOW_map_0.jpg`).
- The river is drivable end to end by skiff now, and the bank and grass meet the water cleanly (`LOW_skiff_1.jpg`, `MED_skiff_2.jpg`).
- Nothing in the world changed in this wave. The skyline is all one height, and nature is plains and smeared slopes.

Top 3 gaps:
1. Density and landmarks: repeated boxes, and few handcrafted places outside the city.
2. Only one building is open at a time, and far floors are empty.
3. Water and nature read poorly from the air.

To raise it by 2: the wave 145 density plan. 10 to 15 handcrafted landmarks, a height-varied skyline, readable rivers and waterfalls, and forest edges, inside budget.

## 7. Missions: 4 (W137 4)
Evidence:
- Four real story missions advance sector 0 to 2, unlocked 1 to 3, and open DEPOT. CONTINUE by finger keeps all of it.
- NEW GAME now resets unlocks, DEPOT, owned safehouses and weapons. Both leftovers from W137 are fixed (table above).
- The content is unchanged: "CONTRACT ELIMINATE OFFICER", "COURIER RUN" and "LINK KILL TRIAL", and a "STREET RACE" banner while driving. There are no authored set pieces, cutscenes or voice.
- The chapter 3 escort timeout is still unexplained.

Top 3 gaps:
1. Content is generic: procedural step kinds, no scripted set pieces, no voice.
2. Rewards feel thin, with no reveal of what a chapter unlocks.
3. Open progression bugs: the chapter 3 escort timeout.

To raise it by 2: the wave 143 plan. Author a first 10 minutes with 3 set-piece story missions (chase, defend, boss), with staging, voice lines and a reward reveal.

## 8. Audio: 4 (W137 4)
Evidence:
- Not heard: the dummy driver was used.
- No audio files changed in this wave. The only audio-side change is the BULWARK radio line ("Shield is back. Shoot it down again, or COLLAPSE it.", w138-integrator).
- The 38 synthesised wave 137 files are still the newest sound. There is no voice-over.

Top 3 gaps:
1. Sample quality: synthesised, not recorded and layered.
2. No voice acting: ORACLE and the citizens are text-only.
3. Nothing has been verified by ear or on a phone.

To raise it by 2: the wave 142 plan. Replace the 30 most-heard sounds with recorded CC0 layers. Add VO for ORACLE and the story missions. Do a listening pass on a real phone, with a mix sheet.

## 9. Stability: 6 (W137 6)
Evidence:
- CI on c11578dc: all 8 Godot shards, the screenshot and visual checks, and android are green.
- 16 processes and about 100 minutes of finger play gave **0 game SCRIPT ERRORs**. The only log errors were the audio fallback and engine teardown leaks at exit.
- Static memory stayed flat at 577 to 606 MB.
- Orphans were 0 to 9, but **126 after the full LOW foes phase**, the same as W137 (not addressed).
- Perf (w138 integrator): LOW 95 of 100 draws, death 106; MED 278k of 280k triangles, death 138; HIGH death 156. All PASS.
- In-play state faults remain:
  - the vehicle pool under heat (7th and 8th rides);
  - camera clipping into untextured space.
- The integrator's full suite: `full_quick` and `integration` still time out, as on the base. The `test_controls_w118` flake is 3 of 24.

Top 3 gaps:
1. No long-session proof: the soak and integration tests time out, and there is no on-device FPS, thermal or memory data.
2. State faults that only show in play: the vehicle pool under heat, and orphans growing through long fights.
3. Known open rows: prop colliders, the highway overlap, grass pop-in, and the chapter 3 escort.

To raise it by 2:
- Get `full_quick`, `integration` and the soak tests passing within their limits.
- Add the heat-on multi-vehicle finger soak, and an orphan check after 80 fights.
- Run real-device FPS and thermal checks on each APK.

## 10. Store-readiness: 4 (W137 3)
Evidence:
- FIXED in play:
  - **version 1.0.0** in ABOUT, the project and both presets (code 10000, rising in CI);
  - a **PRIVACY POLICY page** in ABOUT (two screens, en/es/hi), reached by finger;
  - a **boot splash** with the game's symbol, not the engine logo;
  - NEW GAME starts clean;
  - menus are 44 px clean;
  - VIBRATE is the only permission, INTERNET is off, and backup is off.
- New files: `docs/PRIVACY_POLICY.md` (final wording), and in `docs/store/` the listing, data safety and content rating drafts, a 512 px icon and a placeholder feature graphic. `check_release_ready.sh` gates all of these.
- Still open:
  - the privacy policy is not hosted (`PRIVACY_URL` is empty), and the publisher's name, contact and date are blank;
  - no screenshots at store size, and no trailer;
  - the feature graphic is a placeholder;
  - the AAB base module is over Play's 200 MB limit until the asset pack split is built;
  - the target SDK is not pinned;
  - no real-device QA;
  - touch labels are English in every language;
  - the privacy text is tiny at 844x390 over a busy backdrop.

Top 3 gaps:
1. Legal and listing: a hosted policy URL, publisher details, the questionnaires submitted, real screenshots, key art and a trailer.
2. Release plumbing: the AAB over 200 MB, an unpinned target SDK, no signed build tested, no device matrix.
3. Polish that reviewers notice: English labels in Spanish and Hindi, a crowded HUD, monster damage spikes, small legal text.

To raise it by 2:
- The owner hosts the policy and fills in the publisher fields.
- Build the asset pack split, so the AAB base is under 200 MB.
- Pin the target SDK and make a signed build.
- Capture 8 screenshots at 1920x1080, and commission key art.
- Localise the button labels.
- Run a closed test on 3 or more real phones, including a haptics check.

---

## Lowest areas (targets for the next waves, per PLAN_137_140)
1. Animation / feel: 3
2. Visuals, Missions, Audio and Store-readiness: 4 each

Before wave 139 starts the art pass, two short fixes are needed, because they still show in play:
- one damage-per-second limit on every source of hero damage, with a test that keeps city events and human foes live;
- the vehicle pool and ENTER target under police heat beyond the 6th vehicle.
