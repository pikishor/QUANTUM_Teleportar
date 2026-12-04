# Wave 137 score (main e4294219, CI green)

Scorer: independent reviewer, touch only. The method and strictness are the same as `docs/sprint/score_w136.md`. Calibration: the owner rated wave 135 at 4/10, and the bar is AAA open-world mobile (Genshin Impact, GTA San Andreas / Vice City mobile, Honkai Star Rail, Asphalt 9 for cars). Scores are strict and use whole numbers. The overall score is the mean of the 10 areas.

## How it was played
- The real main scene (`Game.force_touch`) was played by fingers only, through the wave 136 critic probe (`godot/tests/dev_w136_critic.gd` on top of `dev_w135_critic.gd`, fingers from `tests/w116_fingers.gd`).
  - It ran from a temporary copy of `godot/` outside the repository. The only change was the viewport: **844x390** instead of 1200x540.
  - Two diagnostic lines were added to the copy's vehicle phase (see Vehicles).
  - A second temporary probe drove the title, pause, CONTINUE and NEW GAME flow by real `InputEventScreenTouch` taps, through `tests/touch_audit_lib.gd`.
  - The copy was deleted afterwards and nothing from it was committed.
- Every run used the Vulkan Mobile renderer on lavapipe under xvfb, with `flock /tmp/w137_godot.lock`. There were 12 processes and about 85 minutes of play.
- **LOW**:
  - walk, a 20 s drive in a sedan, and flights over the city, mountain and river at 150 and 400 m, at 9 h and 18.3 h;
  - the map;
  - **all 79 foes**, in one process with no timeout;
  - vehicles: sedan, sport, bike, heli, tank and skiff, over four processes;
  - menus and saves.
- **MED**:
  - walk, drive, flight at 18.3 h and the map;
  - 8 foes, including the pouncer, bulwark and broodmother;
  - vehicles: sedan, sport, bike, heli, tank and skiff;
  - menus and saves.
  - Unlike wave 136, every MED phase ran to the end.
- Frames are in `docs/sprint/score_w137/`. Single 844x390 frames are named `<TIER>_<phase>.jpg`, and `sheet_*.jpg` are contact sheets.
- Audio could not be heard: the headless run fell back to the dummy driver. The audio score comes from the code and the wave 137 audio log.
- Code evidence comes from the wave 137 area logs, `docs/sprint/progress/w137-*.md`. They are cited as `w137-<area>#<row>` against the audit rows in `docs/sprint/audit_w137/*.md`.

## Checks of the wave 137 fixes in play

| Fix | In play at 844x390 | Verdict |
|---|---|---|
| Pouncer takes damage (W136: 0 damage in 12 s) | LOW: dropped in **1.0 s** (70 to -12 hp). MED: dropped in **0.4 s** | FIXED |
| Story advances | 4 story missions finished (set up by code, as in `test_missions_w137`): sector 0 to 1 to 2, story chapter 0 to 2, DEPOT safehouse opens. MISSIONS board (by finger) offers "STORY THE HARVEST FLOOR" (`LOW_missions_board.jpg`). Same on MED | FIXED |
| CONTINUE keeps the save | PAUSE, EXTRAS, ABORT TO MENU, then CONTINUE, all by finger: sector 2, chapter 2, 4 story missions done and 4321 credits kept. No retired-campaign banner (`LOW_continue.jpg`). LOW and MED | FIXED |
| NEW GAME is safe | One tap: nothing erased, the cell reads "TAP AGAIN: ERASE SAVE" in red (`LOW_newgame_armed.jpg`). The second tap starts over (credits 0, sector 0, chapter 0) and `save.cfg.old` is kept. Two leftovers: `unlocked` stays 3 and the DEPOT safehouse stays open in the new game | FIXED, two leftovers |
| Vehicle cameras | The tank chase view still looks down at a building with the tank barely in frame (`LOW_veh_tank_2.jpg`). The LOW bike again ends nosed into a wall at 0 km/h (`LOW_veh_bike_3.jpg`). The heli and car views are fine. Only the stunt-ramp clip was changed (`camera_rig.gd` `ramp_clear`) | NOT FIXED |
| Menus fit the phone | Title (fresh and with a save), EXTRAS, ABOUT, OPTIONS, pause, pause OPTIONS and pause EXTRAS: **0 geometry findings** (size, overlap, off screen) on every screen, LOW and MED. Phone BACK closes pause OPTIONS and ABOUT | FIXED |

## Scores

| Area | W136 | W137 | Change |
|---|---|---|---|
| Visuals | 4 | 4 | 0 |
| Animation / feel | 3 | 3 | 0 |
| Controls | 4 | 5 | +1 |
| Combat | 4 | 5 | +1 |
| Vehicles | 4 | 4 | 0 |
| World | 5 | 5 | 0 |
| Missions | 3 | 4 | +1 |
| Audio | 3 | 4 | +1 |
| Stability | 6 | 6 | 0 |
| Store-readiness | 2 | 3 | +1 |
| **Overall (mean)** | **3.8** | **4.3** | **+0.5** |

Wave 137 fixed what it set out to fix: the core functions the wave 136 audit found broken. Saves, story, NEW GAME, the pouncer, the menus and the touch layout all hold up when played by finger. The overall score rises by half a point. It does not rise further for three reasons:
- the look, animation and content did not change in this wave, and they are still far below the AAA bar;
- vehicles showed new faults in play, although their audit rows pass in the tests;
- every lift in this wave comes from removing faults. None of it comes from new quality.

---

## 1. Visuals: 4 (W136 4)
Evidence:
- `sheet_LOW_street_drive.jpg`, `LOW_walk_look0.jpg`: the neon street and shopfronts still read well. The LOW picture is still soft: the Mobile renderer gives bilinear 0.67x. Wave 137 only removed the FSR warning; the image is the same (w137-stability#9 PARTLY FIXED).
- `LOW_veh_sport_2.jpg`, `LOW_veh_sedan_2.jpg`, `MED_drive_04.jpg`: the cars are the same smooth toys with flat paint. A drive by finger ends in a "BACKING OUT" crawl.
- `MED_drive_02.jpg`: the stunt ramp on the avenue now has a striped deck and a collider. It is no longer the flat blue wedge (w137-w136left#4).
- `LOW_foe_em_bulwark.jpg`: the bulwark's flat hex card is gone (w137-w136left#5).
- `LOW_fly_mount_h90_150.jpg`, `MED_fly_mount_h183_150.jpg`: the mountains up close are still smeared white and brown.
- `LOW_fly_river_h90_150_side.jpg`, `MED_fly_river_h183_150_side.jpg`: the river is still not readable from 150 m.
- `LOW_fly_city_h90_400_side.jpg`: from 400 m the city is still a carpet of boxes of one height (w137-w136left#9 NOT FIXED).

Top 3 gaps:
1. Vehicles and many props are low-poly with flat materials, so the cars look like toys.
2. Terrain, mountains and rivers have no surface detail at play distance, and water is not readable from the air.
3. LOW is soft: there is still no upscaler or sharpening on Mobile. The lighting is flat: no reflections, weak shadows, the same haze at every hour.

To raise it by 2: the wave 139 art pass. One lighting and post rig, sharpening on Mobile (CAS), and scanned PBR on terrain, rock and water. Real CC0 models for the 10 most-seen vehicles. A height-varied skyline.

## 2. Animation / feel: 3 (W136 3)
Evidence:
- `export_presets.cfg` now has `permissions/vibrate=true`, and OPTIONS shows VIBRATION ON (`LOW_menu_title_options.jpg`). The code buzzes on hull hits, crashes, hard landings and button taps (w137-audio#A1, A8, A13). None of this was felt: there is no device.
- All motion is still procedural springs with no mocap. In `sheet_LOW_foes.jpg` the hero runs in one pose while firing, with no aim offset and no hit reaction.
- `LOW_veh_bike_3.jpg`: the bike is pinned at 0 km/h against a wall with no crash response. `LOW_veh_tank_2.jpg`: the tank stands at 0 km/h.

Top 3 gaps:
1. There is no mocap. Gaits, aiming, reloading, entering and exiting vehicles, and hit reactions are all procedural.
2. Impact is thin: no hit-stop, and foes do not stagger. The new haptics are unproven on a device.
3. Vehicles lack weight: no suspension pitch, roll or body lean.

To raise it by 2: the wave 140 plan. A CC0 mocap set in blend trees with foot IK. Hit-stop and stagger. Vehicle body motion. A haptics check on a real phone.

## 3. Controls: 5 (W136 4)
Evidence:
- These all worked by finger on LOW and MED: stick, swipes, FIRE, ENTER, EXIT, GAS, NITRO, UP, FLY, the minimap (opens), ZOOM 1/2/4, CLOSE, PAUSE, MISSIONS, OPTIONS, EXTRAS, ABORT TO MENU, CONTINUE, NEW GAME twice, ABOUT and phone BACK.
- No menu screen has a target under 44 px, an overlap, or anything off screen (geometry check above).
- Code: the SCOPE and AIM chip, TELEPORT as one thumb gesture, and a real MOVE BUTTONS editor. FLY no longer opens the debug box. Button spacing is clamped and the pad list scrolls (w137-controls#1 to #10). OPTIONS > BUTTON LAYOUT opens the editor (`LOW_menu_title_options.jpg`).
- Still: 13 on-foot controls at 844x390 (`LOW_walk_0.jpg`). ORACLE subtitles still sit over the left chips (FLY and VIEW): `LOW_foe_em_bulwark.jpg`, `LOW_veh_bike_3.jpg` (w137-w136left#7 NOT FIXED).
- Touch driving is weak: on LOW the sedan covered 85 m in 20 s at 4 to 15 km/h on the HUD (`sheet_LOW_street_drive.jpg`). On MED it covered 106 m.
- Menus still act on finger DOWN (w137-controls#15 NOT DONE).

Top 3 gaps:
1. The HUD is crowded: 13 controls on foot, subtitles over chips, and the MORE cluster cannot be moved in the editor (w137-controls open problems).
2. Driving by touch is slow and fiddly: crawl speeds, BACKING OUT, a bike stuck on a wall. There are no Asphalt-style assists.
3. Menus press on touch-down with no slide-off cancel, and button labels are English in every language.

To raise it by 2: cut the on-foot cluster to 8 or fewer, with context buttons. Add a banner and subtitle lane that never covers a control. Add touch steering assists (auto-throttle, lane hold, kerb and wall recovery). Make menus act on release.

## 4. Combat: 5 (W136 4)
Evidence:
- LOW, **all 79 foes**, carbine by swipe and FIRE: **66 dropped** (W136: 28 of 35 tried). Most fell in 0.2 to 7.8 s. The **pouncer dropped in 1.0 s** (W136: 0 damage).
- MED, 8 foes: 7 dropped. The pouncer took 0.4 s, the brute 3.6 s, the broodmother 6.2 s.
- 13 alive after 12 s on LOW:
  - Six verb bosses: overseer, smelter, bulwark, hound, skimmer, phasewright. The **bulwark still took 0 damage** on LOW and MED. It now has a cue: ORACLE says "The Bulwark's shield eats every shot" and a "WALL: NO LEDGE" tag shows (`LOW_foe_em_bulwark.jpg`).
  - Four big bosses with 1700 to 2000 hp. These are fair at 12 s.
  - Three water species spawned on a street 8 to 11 m under the ground (reef_lurker, kraken_arm). This comes from the probe's spawn spot, not from the game.
- Hero damage spikes remain:
  - sand_leviathan 575 hp in 6 s;
  - air_gunship 346 hp;
  - storm_drake 338 hp;
  - broodmother 297 hp in 4 s.
- Code: all 18 combat audit rows were FIXED with fail-first tests (w137-combat). The sticky-nova crash, the weapon ray after BLINK, kill credit, honest damage numbers with a soak colour, charge-tap feedback, and deny cues for THROW and GADGET.

Top 3 gaps:
1. Boss readability: the bulwark is still immune to a touch player who stands and shoots. "Flank it" needs a clear on-screen weak point, not only a voice line.
2. Shallow enemy behaviour: most foes moved 0 to 4 m in a fight. There is no cover or flanking.
3. Damage spikes from big monsters (300 to 575 hp in a few seconds), with no readable telegraph in the frames.

To raise it by 2: weak-point markers and stagger windows on every verb boss. Hit reactions and hit-stop. Cover and flank AI for the mid tier. Telegraphs on every big-monster attack, and a damage-per-second limit on the hero.

## 5. Vehicles: 4 (W136 4)
Evidence:
- In one process, cars entered by finger:
  - LOW sedan 21 m and sport 25 m (`LOW_veh_sport_2.jpg`);
  - MED sedan 25 m, sport 20 m, bike 48 m (74 km/h) and heli 107 m (81 m up);
  - LOW tank on its own: 21 m, bike 23 m, heli 108 m.
- **New fault, seen in 4 of 4 processes:** the third or later vehicle spawned in one session is deactivated before the hero reaches it. The probe's diagnostics read "visible false, active false" with 16 cars in the list, so no ENTER is shown.
  - LOW: bike, heli and tank, after a sedan and a sport (`LOW_veh_bike_0near_vanished.jpg`).
  - MED: the tank, after 4 rides.
  - On MED, ENTER then took a **passing police car (vael_patrol)** instead. That is the wrong-target fault of w137-vehicles#4/#5, now in play.
  - The probe spawns with `spawn_parked`, the same call the game uses for parked cars. Whether a player hits this in normal play is not proven.
- **Skiff:**
  - LOW: seated, but moved 0 m. The hull is 1.9 m under the water line, and the hero ends up swimming with the on-foot HUD (`LOW_skiff_3.jpg`, two processes).
  - MED: "not seated".
  - W136: the skiff seated and moved.
- Cameras: unchanged. The tank view looks at a building (`LOW_veh_tank_2.jpg`), and the LOW bike sits on a wall at 0 km/h (`LOW_veh_bike_3.jpg`).
- The drive runs give the same picture: LOW 85 m in 20 s with 4 to 15 km/h shown; MED 106 m.
- Code: all 21 vehicle audit rows are FIXED in tests (w137-vehicles), among them ride ownership, a single ENTER decision, police pathing and the traffic passing a wreck. Row 20 is FIXED as a mechanism only.

Top 3 gaps:
1. In play, ENTER and vehicle life are still unreliable: parked vehicles vanish under the car cap, ENTER takes a passing police car, and the skiff sinks or does not seat.
2. Handling and camera: crawl speeds on touch, no wall or kerb recovery, and the tank and bike chase cameras are blocked in streets.
3. Models and physics read as toys. Traffic and police are still simple.

To raise it by 2: a finger-played vehicle soak in CI that enters, drives and exits all 12 kinds in one session, on LOW and MED. Fix the cap and pool deactivation, and the skiff's water spawn and ENTER. Add an obstruction-aware chase camera with per-class distance. Add touch handling assists.

## 6. World: 5 (W136 5)
Evidence:
- Flights at 150 and 400 m over the city, the highest mountain and the HIGHLINE RIVER at 9 h and 18.3 h ran smoothly on LOW and MED. The climb times were 14 s and 23 s, and no hole or pop was seen (`sheet_LOW_air.jpg`).
- The map opens by finger with 79 places and 18 % charted (`LOW_map_0.jpg`).
- Code: 15 of 16 world rows were FIXED.
  - 58 % of the city's doors now lead into a building you can walk into (was 4.5 %).
  - Rain and lightning stay out of rooms.
  - Events no longer spawn on missions.
  - The time of day is saved.
  - Shop doors have shopkeepers.
- Rows 1 to 3 of w137-w136left: the creek, the waterfalls and the river beds are fixed.
- The look is unchanged. The skyline is all one height. Nature outside the city is plains and smeared slopes with few landmarks (w137-w136left#9 NOT FIXED).

Top 3 gaps:
1. Density and landmarks: a skyline of repeated boxes, and few handcrafted places outside the city.
2. Only one building is open at a time, and floors away from the hero are empty (w137-world#15 NOT FIXED, budget).
3. Water and nature read poorly from the air and at play height.

To raise it by 2: the wave 145 density plan. 10 to 15 handcrafted landmarks, a height-varied skyline, readable rivers and waterfalls, and forest edges, inside budget.

## 7. Missions: 4 (W136 3)
Evidence:
- Story progression, CONTINUE and NEW GAME now work in play (see the table above, LOW and MED, 0 script errors).
- The MISSIONS board offers the next story chapter (`LOW_missions_board.jpg`).
- Code: all 21 mission rows FIXED (w137-missions). Result-card pay, idle steps, street jobs over a mission, and weapon routes that name content the game offers.
- The content is still generic procedural contracts: "CONTRACT LINK KILL TRIAL", "COURIER RUN", "HACK NODE", "ELIMINATE OFFICER". There are no authored set pieces, cutscenes or voice.
- NEW GAME leaves `unlocked = 3` and the DEPOT safehouse open (see above).
- The chapter 3 escort timeout is unexplained (w137-stability#12 NOT FIXED).

Top 3 gaps:
1. Content is generic: procedural step kinds, no scripted set pieces, no voice.
2. Progression leftovers: unlocks that survive NEW GAME, and the intermittent chapter 3 escort timeout.
3. Rewards feel thin: credits and weapon mods only, and no reveal of what a chapter unlocks.

To raise it by 2: the wave 143 plan. Author a first 10 minutes with 3 set-piece story missions (chase, defend, boss), with staging, voice lines and a reward reveal. Reset every unlock on NEW GAME.

## 8. Audio: 4 (W136 3)
Evidence:
- Not heard: the dummy driver was used.
- Code: all 18 audio rows FIXED with tests that read what really plays (w137-audio).
  - Aircraft engine loops (rotor, prop, jet).
  - The kill-confirm sound has its own family.
  - The radio no longer stops the score. Combat, chase and boss music play over the radio.
  - Steps by surface outside the city.
  - Vehicle weapon sets and crash layers.
  - A sound on a hull hit.
  - Enemy footsteps.
  - Distant booms with sound delay.
- The 38 new files are synthesised (`tools/audio/make_w137.py`). The sample quality the owner called "Tetris" is unchanged, and there is still no voice-over.

Top 3 gaps:
1. Sample quality: synthesised, not recorded and layered.
2. No voice acting: ORACLE and the citizens are text-only.
3. Nothing has been verified by ear or on a phone: the mix levels, the new radio and score logic, and the 18 ms haptic ticks.

To raise it by 2: the wave 142 plan. Replace the 30 most-heard sounds with recorded CC0 layers. Add VO for ORACLE and the story missions. Do a listening pass on a real phone, with a written mix sheet.

## 9. Stability: 6 (W136 6)
Evidence:
- CI on e4294219: all 8 Godot shards, the screenshot and visual checks, and android are green.
- 12 processes and about 85 minutes of finger play gave **0 game SCRIPT ERRORs**. The only log errors were the audio fallback and engine teardown leaks at exit.
- Static memory stayed flat at 574 to 606 MB.
- Orphans were 0 to 9, but **126 after the full LOW foes phase** (79 fights, 22 minutes).
- Perf (wave 137 integrator): LOW death 106, MED 125, HIGH death 154. That is more headroom than W136's 112 of 115, 147 of 150 and 168 of 170.
- Code: save integrity FIXED (w137-stability#1 and #2, proven in play above). PlayTimers freeze on pause (#7). A 30 fps cap on menus (#10).
- NOT FIXED: invisible prop colliders (#13), highway overlap (#14), LOW grass pop-in (#15), and soak tests that still time out (#16).
- In-play state faults: vehicles deactivated under the car cap, and the skiff sinking under the hero.

Top 3 gaps:
1. No long-session proof: the soak tests time out, and there is no on-device FPS, thermal or memory data.
2. State faults that only show in play: the vehicle cap and pool, the skiff, and orphans growing through long fights.
3. Known open rows: prop colliders, the highway overlap, grass pop-in, and the chapter 3 escort.

To raise it by 2: get the soak tests passing within their original limits. Add the multi-vehicle finger soak (see Vehicles) and an orphan check after 80 fights. Close the 5 open stability rows. Run real-device FPS and thermal checks on each APK.

## 10. Store-readiness: 3 (W136 2)
Evidence:
- FIXED in play:
  - NEW GAME asks for a second tap and keeps `save.cfg.old`.
  - EXTRAS > ABOUT has credits, the engine's licences and a privacy summary, with PREV, BACK and NEXT, and phone BACK closes it (`LOW_menu_about.jpg`).
  - Menus are 44 px clean.
- Code: Android BACK works on death, win and cutscene screens and while loading. The debug box no longer opens from FLY. VIBRATE is declared (w137-ui, w137-controls#5, w137-audio#A1).
- Still open:
  - `version/name="0.1.0"`, `version/code=1`. The ABOUT page shows "VERSION" with no number visible at 844x390, and `application/config/version` is not set in `project.godot`.
  - `docs/PRIVACY_POLICY_DRAFT.md` is still a draft, and no URL is hosted (`AboutScreen.PRIVACY_URL` is empty).
  - Touch button labels are English in every language.
  - No store art, trailer or rating questionnaire, and no real-device QA.

Top 3 gaps:
1. Legal and listing: a hosted privacy policy, a rating questionnaire, store art and a trailer.
2. Release plumbing: a real version number shown in the game, a device test matrix, and the haptics checked on a device.
3. Polish that reviewers notice: English labels in Spanish and Hindi, a crowded HUD, and vehicles that vanish.

To raise it by 2: the owner hosts the privacy URL. Set the version (1.0.0, code 2 or higher) and show it in ABOUT. Produce the store kit (icon, 8 screenshots, a short video). Localise the button labels. Run a closed test on 3 or more real phones.

---

## Lowest areas (targets for the next waves, per PLAN_137_140)
1. Store-readiness and Animation / feel: 3 each
2. Visuals, Vehicles, Missions and Audio: 4 each

The next lift has to come from new quality: art (wave 139), animation (wave 140), audio (wave 142) and authored missions (wave 143). Before those, vehicles need a short fix round, because their audit rows pass in the tests but the faults still show in play.
