# Wave 136 baseline score (main f8101067, CI green)

Scorer: independent reviewer, touch only. Calibration: the owner rated wave 135 at 4/10, and the bar is AAA open-world mobile (Genshin Impact, GTA San Andreas / Vice City mobile, Honkai Star Rail, Asphalt 9 for cars). Scores are strict and use whole numbers. The overall score is the mean of the 10 areas.

## How it was played
- The real main scene (`Game.force_touch`) was played by fingers only, through the wave 136 critic probe (`godot/tests/dev_w136_critic.gd`, fingers from `tests/w116_fingers.gd`). It ran from a temporary copy whose only change was the viewport: **844x390** instead of 1200x540. That copy was not committed.
- Both runs used the Vulkan Mobile renderer on lavapipe under xvfb, with `flock /tmp/w137_godot.lock`.
- **LOW**: walk, drive a sedan for 20 s, fly (city, mountain and river at 150 and 400 m, 9 h and 18.3 h), map, 35 foes, and 6 vehicles (sedan, sport, bike, heli, tank, skiff).
- **MED**: walk, drive, fly at 18.3 h, map, 7 foes and vehicles. The probe hit its 1700 s timeout during the helicopter, so MED tank and skiff were not reached.
- The LOW foes phase also hit its timeout after 35 of about 80 ids. The vehicles were then run in a second LOW process.
- Frames are in `docs/sprint/score_w136/`: single 844x390 frames named `<TIER>_<phase>.jpg`, plus `sheet_*.jpg` contact sheets.
- Audio could not be heard: the headless run fell back to the dummy driver. The audio score comes from code and the verified audit.
- Code evidence comes from the verified function audit in `docs/sprint/audit_w137/*.md`, which lists about 145 flaws. Row numbers are cited as `audit/<file>#<row>`.

## Scores

| Area | Score /10 |
|---|---|
| Visuals | 4 |
| Animation / feel | 3 |
| Controls | 4 |
| Combat | 4 |
| Vehicles | 4 |
| World | 5 |
| Missions | 3 |
| Audio | 3 |
| Stability | 6 |
| Store-readiness | 2 |
| **Overall (mean)** | **3.8** |

Wave 136 improved the look of the world: the city from the air, the mountain silhouettes and the remodelled foes are clearly better. Three things hold the overall below the owner's 4 for wave 135:
- the strict AAA bar;
- the verified audit, which shows broken core functions (save and CONTINUE, story progression, vehicle deletion, haptics);
- a phone-size render (844x390, LOW), which exposes a crowded HUD and a soft picture.

---

## 1. Visuals: 4
Evidence:
- `sheet_LOW_street_drive.jpg`, `LOW_walk_look0.jpg`: neon street signage and lit shopfronts read well. Even so, the LOW picture is soft. The Mobile renderer drops FSR to bilinear at 0.67x scale (log line: "FSR1 3D scaling is only available when using the Forward+ renderer"; audit/stability#9).
- `LOW_veh_sport_2.jpg`, `LOW_drive_03.jpg`, `MED_drive_02.jpg`: the cars are smooth low-poly toys with flat paint, no reflections and printed plates. A flat blue stunt-ramp wedge with no texture stands on the main avenue in both drive runs.
- `MED_veh_heli_1.jpg`: a plain white helicopter with no texture, flown between glassy towers whose wall panels read as flat outline boxes.
- `LOW_fly_mount_h90_150.jpg`, `MED_fly_mount_h183_150.jpg`: up close the mountains are smeared white and brown blobs with no rock detail.
- `LOW_fly_river_h90_150_side.jpg`, `MED_fly_river_h183_150_side.jpg`: from 150 m over the biggest river, the "river" view shows a flat green or brown plain and no water you can read.
- `MED_fly_city_h183_400_side.jpg`: from 400 m the city is a carpet of near-identical boxes with pink roof rims, and all the towers are about one height.

Top 3 gaps:
1. Vehicles and many props are low-poly with flat materials and no real PBR. Cars look like toys beside the city.
2. The terrain, mountains and rivers have no surface detail at play distance. Water is not readable from the air.
3. LOW image quality is soft, and the lighting is flat: no reflections, weak shadows, and the same grey haze at every hour.

To raise it by 2: one art-direction pass (wave 139) with a single lighting and post rig, a working upscaler or sharpen on Mobile, and scanned PBR on terrain, rock and water. Also replace the 10 most-seen vehicle models with CC0 assets of real detail, and remove the untextured ramp.

## 2. Animation / feel: 3
Evidence:
- Code: all hero and NPC motion is procedural springs (`scripts/characters/locomotion.gd`, ARCHITECTURE "Character motion"). There is no mocap library, and the hands are static curls. `docs/AAA_GAP.md` #7.
- Frames `sheet_LOW_foes.jpg`: the hero runs in one forward pose while firing. There is no aim offset, and he does not react to hits.
- Haptics cannot work: `export_presets.cfg` has `permissions/vibrate=false`, and the release gate forbids it (audit/audio#A1, audit/stability#4). A vehicle under fire has no shake, sound or haptic (audit/audio#A8).
- `LOW_veh_bike_2.jpg`: the bike is pinned at 0 km/h against a wall with no visible crash or recoil response.

Top 3 gaps:
1. There is no mocap. Gaits, aiming, reloading, climbing, entering and exiting vehicles, and hit reactions are all procedural, and it shows.
2. There is no haptics at all, and impact feedback is thin: no hit-stop, little camera shake, and no damage reactions in vehicles.
3. Vehicles lack weight: no suspension pitch, roll or body lean that sells speed and impact.

To raise it by 2: retarget a CC0 mocap set (locomotion, aim, reload, hit reactions, vehicle entry) into blend trees with foot IK. Turn on VIBRATE and wire the unused `explosion` / `sprint` GameFeel profiles. Add hit-stop, shake and body reactions. This is the wave 140 plan.

## 3. Controls: 4
Evidence:
- By finger, the stick, view swipes, FIRE, ENTER, EXIT, GAS, UP, FLY, the minimap tap, ZOOM 1/2/4 and CLOSE all worked on LOW and MED. The probe reports "a finger on the minimap opened it: true; CLOSE by finger closed it: true".
- `LOW_walk_0.jpg`: 13 on-foot buttons at 844x390 (FLY, CROUCH, RELOAD, ABILITY, MORE, pause, weapon, BLAZE, ZIP, SWING, JUMP, FIRE, stick). The tank shows 9 buttons and the helicopter 8 (`LOW_veh_tank_2.jpg`, `MED_veh_heli_1.jpg`).
- `sheet_LOW_foes.jpg`, `LOW_drive_01.jpg`: ORACLE subtitles cover the FLY chip, and "WANTED LOST" sits on the crosshair.
- Audit controls: 5 broken rows.
  - Scoped weapons cannot aim down sights on foot outdoors (#3).
  - The title mechanic, QUANTUM TELEPORT hold-to-aim, cannot be reached on touch (#4).
  - Holding FLY opens the hidden debug FPS box (#5).
  - The left-hand layout covers the minimap (#2).
  - The pad list cannot be scrolled (#1).
  - About 120 menu targets are under 44 px (#11).

Top 3 gaps:
1. The game's own signature mechanic (teleport hold-to-aim) and aiming down sights are unreachable on a phone.
2. The HUD is crowded: 13 buttons plus banners that overlap the crosshair and each other, and there is no real touch-layout editor (#10).
3. Small and overlapping hit targets: the BUTTONS size grows the discs but not the gaps between them (#6), and HUD SIZE 0.8 shrinks buttons below 44 px.

To raise it by 2: fix all 15 control audit rows (wave 137). Make TELEPORT and ADS one-thumb gestures. Cut the on-foot cluster to 8 or fewer, with context buttons. Add a real drag-and-resize layout editor. Add a banner layout that never covers the crosshair.

## 4. Combat: 4
Evidence:
- LOW, 35 foes, carbine by swipe and FIRE: 28 dropped in 0.2 to 7.6 s (for example the brute, warden 6.2 s, hivemother 7.2 s, strider 2.4 s).
- 7 were still alive after 12 s. Five of them are armoured "verb" bosses, alive by design.
- `em:pouncer` took **0 damage in 12 s** (hp 70 to 70) while it moved 14.5 m: the hero cannot hit it at all (`LOW_foe_em_pouncer.jpg`).
- MED: bulwark at 2200 to 2200 hp while the hero lost 144 hp. The broodmother took 400 hp from the hero in 4.2 s, a spike (`MED_foe_em_bulwark.jpg`).
- Audit combat: 1 crash and 3 broken rows.
  - A stuck STICKY NOVA gives a script error every physics frame (#1).
  - BLINK breaks the weapon ray for the whole session (#2).
  - There is no ADS outdoors (#3).
  - Melee and damage-over-time kills give no credit (#4).
  - Damage numbers show the full weapon damage while the foe takes 8 to 60 % of it (#5).

Top 3 gaps:
1. Correctness: the crash, the broken weapon ray after BLINK, kills that give no credit, and damage numbers that lie.
2. Feedback and readability: foes are small at 20 to 35 m behind clutter, verb bosses show no clear "how to hurt me", and quick taps on charge weapons fail with no cue (#9).
3. Shallow enemy behaviour: foes mostly stand and shoot (moved 0.4 to 7 m in most fights). There is little cover use or flanking.

To raise it by 2: fix all 18 combat audit rows. Give every boss a readable weak-point cue. Add hit reactions and stagger plus hit-stop. Give mid-tier foes cover and flank AI. Check every one of the about 80 foes for damage taken from a touch player, including the pouncer.

## 5. Vehicles: 4
Evidence:
- LOW and MED: sedan, sport, bike and heli all ENTER by finger and move 19 to 25 m (heli 108 m and 81 m up). LOW tank and skiff also seat and move.
- Drive runs: on LOW the sedan covered 102 m in 20 s; on MED only 69 m, stopping at the blue ramp (`MED_drive_02.jpg`).
- `LOW_veh_bike_2.jpg`: the bike sits at 0 km/h nosed into a wall.
- `LOW_veh_tank_2.jpg`: the chase camera shows a building, with the tank barely in view.
- `LOW_veh_skiff_2.jpg`: an awkward close camera.
- Audit vehicles: 7 broken rows.
  - The vehicle you leave is deleted, including the garage car (#1).
  - CALL CAR is refused outside the city (#2).
  - Nitro fires in hard turns on touch (#3).
  - ENTER takes a door, or hijacks a passing car (#4, #5).
  - Police ram helicopters overhead and drive through blocks (#6).
  - WANTED shows HIDDEN while police are on you (#7).
  - Traffic is deleted in view (#13) and never goes around a wreck (#14).

Top 3 gaps:
1. Ownership is broken: vehicles vanish on exit, and ENTER picks the wrong target.
2. Handling and camera: low top speeds on touch, poor wall and kerb handling, and the camera is blocked in streets (tank, bike).
3. Traffic and police AI are primitive: deletion in view, no going around obstacles, beelining through blocks.

To raise it by 2: fix all 21 vehicle audit rows. Persist vehicles the player has left. Tune touch handling against Asphalt-style assists, with an obstruction-aware chase camera. Add traffic lane-change and overtaking, and police pathfinding on the road graph.

## 6. World: 5
Evidence:
- `LOW_fly_city_h90_400_side.jpg`, `MED_fly_city_h183_400_side.jpg`: a large city ringed by mountains and coast, clear from 400 m. Flight is smooth (150 m in 14 s, 400 m in 23 s), with no pop or hole seen.
- `LOW_map_0.jpg`, `MED_map_z2.jpg`: the map has 79 discoverable places, named districts and filters (TANKS + AIR 37, SITES 32). It reports 18 % charted.
- `LOW_walk_look0.jpg`: the street has crowds, parked cars, traffic and shop signage.
- Audit world: 876 of the 972 walk-in towers cannot be entered (#1). Only 96 buildings are multi-floor (#4). It rains inside rooms (#3). City events overlap story missions (#7). The time of day is not saved (#13).
- Visuals at play height: the mountains are blobs and the river is unreadable from the air (see Visuals).

Top 3 gaps:
1. The scale is there, but the density is not: the city is repeated boxes of one height, and nature outside it is empty plains and slopes with few landmarks.
2. Interiors: 90 % of the "walk-in" towers are blocked, and only one building is open at a time (#15).
3. World systems leak: indoor weather, events spawning on missions, and the teleport marker surviving a door.

To raise it by 2: fix the 15 world audit rows (above all, outer towers open). Add 10 to 15 handcrafted landmarks and a height-varied skyline. Add readable rivers, waterfalls and forest edges. This is the wave 145 density plan.

## 7. Missions: 3
Evidence:
- Frames: HUD objectives are generic procedural contracts ("CONTRACT LINK KILL TRIAL", "COURIER RUN", "RUN DOWN TARGET", "QUANTUM CORES 0/6"). There are no authored set pieces. `docs/AAA_GAP.md` #13.
- Audit missions: 4 broken rows.
  - CONTINUE resumes a retired old-campaign chapter (#1).
  - Story chapter and sector never advance, so their gates stay locked (#2).
  - EXTRAS > NEW GAME wipes the save in one tap (#3).
  - Cleared camps reset on CONTINUE (#5).
- Also: result-card pay is wrong (#6), idle steps auto-complete with full pay (#11), and street jobs auto-start mid-mission (#10).

Top 3 gaps:
1. Progression is broken: the story never advances, CONTINUE goes back to the wrong chapter, and saves are wiped.
2. Content is generic: procedural step kinds, no scripted set pieces, cutscenes or voice.
3. The reward loop is wrong or opaque: pay mismatches, unlock hints point at content that is never offered, and tabs are cut by default.

To raise it by 2: fix all 21 mission audit rows and prove CONTINUE and progression with tests. Author a first 10 minutes with 3 set-piece story missions (chase, defend, boss) using real staging and rewards. This is the wave 143 plan.

## 8. Audio: 3
Evidence:
- 754 audio files exist in `godot/assets/audio`, and music is in stems (`mus_chase_*`). They are mostly synthesised or CC0 (`docs/AAA_GAP.md` #8 and #9; the owner said they "sound like Tetris"). There is no voice acting.
- Not heard in this run: the dummy audio driver was used.
- Audit audio: 4 broken rows.
  - There is no vibration (A1).
  - The kill-confirm sound is dropped (A2).
  - Player-flown helicopters, planes and jets have **no engine sound** (A3).
  - Music can stop for the whole session after death with the radio on (A4).
- Also: no combat or boss music while the radio is on (A5), vehicle rockets use the rifle `shot` (A9), crashes play the hit-marker tick (A10), and footsteps depend only on height (A6).

Top 3 gaps:
1. Missing and placeholder sounds: aircraft engines, vehicle weapons, crashes, natural-ground footsteps.
2. The adaptive music breaks: it stops, the radio overrides combat music, and pause starts the score.
3. Sample quality: synthesised, not recorded and layered. There is no voice-over.

To raise it by 2: fix A1 to A18. Replace the 30 most-heard sounds with recorded CC0 layers (guns, engines, impacts, footsteps by surface). Build a combat-aware music state machine that ducks the radio. Add positional ambience per biome. This is the wave 142 plan.

## 9. Stability: 6
Evidence:
- CI on f8101067: all 7 Godot test shards, the screenshot and visual checks, and android are green (`gh api .../check-runs`). There are 396 `test_*.gd` suites.
- About 40 minutes of finger play over 3 processes (LOW, LOW vehicles, MED) gave **0 game SCRIPT ERRORs**.
- Static memory stayed flat at 564 to 598 MB through walk, drive, fly, foes and vehicles, with 0 to 9 orphans. The only log errors were the audio fallback, the FSR warning, and engine teardown leaks at exit.
- Perf (review_w136): LOW death 112 of 115, MED 147 of 150, HIGH 168 of 170. All are within limits but at the edge.
- Audit stability: 4 broken rows. CONTINUE wipes cleared alien sites and bosses (#1) and interior jobs (#2). RESET leaves 7 profile files (#3). Haptics are impossible (#4). The whole-game soak tests time out on main (#16). The pause menu does not freeze timers (#7).

Top 3 gaps:
1. Save integrity: CONTINUE and RESET lose or keep the wrong state.
2. No long-session proof: the soak tests time out, leak limits were widened (#17), and there is no on-device FPS or thermal data.
3. Perf headroom is almost zero at every tier (112/115, 147/150, 168/170), so any content wave risks going over.

To raise it by 2: fix the 17 stability audit rows. Get the soak tests passing within their original limits. Add a save round-trip test for every system. Freeze timers properly on pause. Recover 10 % perf headroom per tier. Run a real-device FPS and thermal check on each APK.

## 10. Store-readiness: 2
Evidence:
- `godot/export_presets.cfg`: `version/name="0.1.0"`, `version/code=1`, `permissions/vibrate=false`.
- `docs/PRIVACY_POLICY_DRAFT.md` is still a draft. There are no in-app credits or licences (audit/ui#20).
- Audit UI: 6 broken rows.
  - HUD SIZE above 105 % pushes BACK off screen (#1).
  - One tap on NEW GAME erases the campaign (#3).
  - BUTTON LAYOUT opens a key-bind screen (#4).
  - First-run hints name buttons that do not exist (#5).
  - Spanish and Hindi are mostly English (#6).
  - Android BACK does nothing on death screens and closes the app while loading (#15).
  - The hidden long-press perf box ships in release (#11).
  - The graphics-recommend prompt repeats on every launch (#16).
- There is no store art, trailer, rating questionnaire or real-device QA (`docs/AAA_GAP.md` #18).

Top 3 gaps:
1. Destructive and broken UX that store reviewers and 1-star reviews hit at once: one-tap save wipe, BACK behaviour, debug overlay in release.
2. Compliance and legal: draft privacy policy, no credits or licences, localisation incomplete.
3. Release plumbing: version 0.1.0, no store listing assets, no device matrix testing, haptics permission off.

To raise it by 2: fix the 23 UI audit rows. Finalise the privacy policy and in-app credits. Add a confirm on every destructive action. Make Android BACK correct everywhere. Strip the debug UI from release. Produce a store listing kit (icon, 8 screenshots, a short video). Run a closed test on 3 or more real phones.

---

## Lowest areas (targets for the next waves, per PLAN_137_140)
1. Store-readiness: 2
2. Animation / feel, Missions and Audio: 3 each

Wave 137 (the function audit) should lift Controls, Combat, Vehicles, Missions, Stability and Store-readiness if the broken rows are really fixed.
