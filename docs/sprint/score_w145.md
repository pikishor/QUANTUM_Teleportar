# Wave 145 score (main f695ffc1)

Scorer: independent reviewer, touch only. Method and strictness as in `docs/sprint/score_w144.md`. Whole numbers; overall = mean of the 10 areas. Bar: AAA open-world mobile.

## How it was played, and what was NOT
- Fresh worktree imported (`godot --import`). Vulkan Mobile on lavapipe under `xvfb-run -s "-screen 0 844x390x24"` at 844x390, every Godot run under `flock /tmp/w137_godot.lock`. Frames and logs in `docs/sprint/score_w145/` (city, hud, mission, hour, wide, logs). Audio is not heard by a person (dummy driver); the Master bus is recorded to a real wav instead.
- **Run 1, plain city + SKYWAY frames** (`tools/w145_city_world.sh`, HUD off, 30 fps fixed): LOW and MED, 7 views each (street noon / dusk, avenue noon, run, skyway noon / dusk / cross). 14 of 14 saved. `city/`.
- **Run 2, HUD tray by finger** (`test_w145_hud_declutter.gd`, rendered, RESULT PASS): base, tray open, 1 s after an ULT blast. `hud/`.
- **Run 3, missions by finger** (`test_w145_mission_touch.gd`, rendered, RESULT PASS, M1..M9): KILL PATROL fought through (2 of 2 steps by play, 8 dropped, 197 shots, 289 m by the stick, 47 game s, 544 cr paid), then FIRESTORM fought through (3 of 3 steps, 3 fuel trucks torched, 19 enemies dropped, 391 shots, 298 m, 78 game s), the dump blows once with the hero 42 m clear, streak x1 on the HUD and x2 on the card, FIRESTORM paid 407 = offer 370 + 10 %. Deaths 0, step fails 0, no god mode. `mission/`.
- **Run 4, fresh-profile first hour** (`test_w145_first_hour.gd`, rendered, PASS, H1..H12): title with PLAY and no CONTINUE, graphics notice under the buttons, PLAY, prologue tap, LANDFALL by finger (17 game s), card pays 300 -> 892 cr, board offers FIRESTORM, FIRESTORM by finger (56 game s, 8 guards, STREAK x2 card), FREE ROAM, goals list (4 of 8 first steps done by play), GPS route, autosave on the profile (CONTINUE next launch). 0 deaths. `hour/`.
- **Run 5, wide checks** (`tools/w145_wide_checks.sh`, `wide/summary.txt`): mix PASS, audit 6/6 PASS (touch audit, menus, screens, W137 touch layout, W144 goals by touch, W145 wide), drive PASS (sedan, 40 s, 305 m, top 22 m/s, orphans 0), fly PASS (city / mountain / river at 150 m and 400 m, two heading sets, 14 s and 23 s climbs), MED critic probe PASS (walk, map, 79 foes: 69 dropped, 10 alive, all 10 bosses lost hp). Every step: 0 script errors, 0 "material is null", 0 "leaked at exit", 0 "still in use", orphans 0.
- **Not done (a gap, not a pass)**: HIGH quality probe (it needs three parts of up to 55 min each on lavapipe), perf gate, CI, flick / multi-touch beyond the audit, heat rides, a fly or drive judged from video (stills and numbers only), audio heard by a human, music judged for taste. The "first hour" is about 4 wall minutes / 2 jobs of a fresh profile, not sixty minutes of play. `mission.log` still prints one "ObjectDB instances leaked at exit" warning (hour, hud, mix, audit, drive, fly, MED: none).

## Does the game feel amped?
Yes, more than any wave since 136, mostly because the city finally reads as a place.
- **Street and skyway: SEEN.** `city/w145_low_skyway_noon.png` shows a glass sky bridge with a light strip spanning the road between two towers, haze, a sun glare shaft, neon shop signs and taxis at street level; `w145_low_avenue_noon.png` has a bridge at the far end of a long avenue, a bus, lit windows and depth haze; `w145_low_street_noon.png` has day light, a crosswalk, awnings, a tree and signage. MED is the same view with more detail. Clearly better than W144's flat street, still low-poly and the hero is stiff.
- **Lighter combat HUD: SEEN.** Base play frame (`hud/w145_hud_1_base.jpg`) has about 10 discs; MORE opens the tray (`w145_hud_2_tray.jpg`: ALT, THROW, MELEE, C4, AMMO, CALL) and it folds after the ULT (`w145_hud_3_blast_1s.jpg`). Same actions, nothing removed. W144's "about 16 buttons" is gone from the default frame.
- **FIRESTORM: fought through by finger twice**, with a smoke / flame dump blast (`mission/c136_LOW_m2_dump_blast_1.jpg`), a 3-star heat HUD and a streak banner. A real objective-guard-explode-payoff loop, but it reuses the street fight; no new verb for the player.
- **Audio mix recorded**: music -20.9 dB, steps -19.5, gun -8.8, blast -13.0 (SFX bus peaks), steps +3.1 dB over the score mean, blasts 15 dB over the score, score ducks to -35 dB under a blast, nothing clips (blast sample peak -1.0 dBFS), 17.4 s real wav at `wide/mix/mix.wav`.
- **Bosses**: air_gunship now 5440 -> 3581 (-34 %, was -7 %) while it took 225 hero hp; MED: overseer -58 %, smelter -24, bulwark -30, hound -34, skimmer -35, phasewright -57, mech_colossus -25, sea_leviathan -67, hive_warden -53. smelter / colossus are still the soft spots (-24 / -25 %).

## Checks of the wave 145 changes
| Change | Evidence | Verdict |
|---|---|---|
| THE SKYWAY sky bridges | 6 city frames per quality with a bridge in view, skyway test | PROVEN (stills) |
| Day light and haze mood | street / avenue frames LOW + MED | SEEN, clear improvement |
| Lighter HUD with a MORE tray | hud test PASS + 3 frames | PROVEN |
| New FIRESTORM job | mission_touch M5..M8 and first_hour H6..H7, 3 steps by play, payoff | PROVEN |
| Whole missions by touch | M1..M9 PASS, KILL PATROL + FIRESTORM, 0 deaths | PROVEN |
| First hour by touch | H1..H12 PASS, fresh profile to autosave | PROVEN (4 min, not an hour) |
| Real audio mix capture + balance | wav 17.4 s, M1..M7 | PROVEN (recorded, not heard) |
| Air gunship takes 34 % | MED probe 5440 -> 3581 | PROVEN |
| 44 px map buttons | audit 6/6 PASS incl. W137 layout and W145 wide | PASS (not re-measured by me) |
| Goals list scrolls | W144 goals by touch inside audit PASS | PASS |
| Fewer quit leaks | 0 "leaked at exit" and 0 "still in use" in 14 runs (W144: 195 RIDs) | PROVEN; one ObjectDB warning left in mission run |
| em:hound material error | 0 "material is null" in all runs incl. MED 79 foes | PROVEN gone |

## Scores

| Area | W136 | W137 | W138 | W139 | W140 | W141 | W142 | W143 | W144 | W145 | Change |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Visuals | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 5 | 6 | +1 |
| Animation / feel | 3 | 3 | 3 | 3 | 4 | 4 | 4 | 4 | 6 | 6 | 0 |
| Controls | 4 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | 6 | 7 | +1 |
| Combat | 4 | 5 | 5 | 6 | 6 | 7 | 7 | 7 | 7 | 7 | 0 |
| Vehicles | 4 | 4 | 5 | 5 | 6 | 7 | 7 | 7 | 7 | 7 | 0 |
| World | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 5 | 6 | +1 |
| Missions | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | 7 | +1 |
| Audio | 3 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 5 | 6 | +1 |
| Stability | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 6 | 7 | 8 | +1 |
| Store-readiness | 2 | 3 | 4 | 4 | 5 | 5 | 5 | 5 | 5 | 6 | +1 |
| **Overall (mean)** | **3.8** | **4.3** | **4.5** | **4.6** | **4.9** | **5.1** | **5.1** | **5.4** | **5.9** | **6.6** | **+0.7** |

## Notes per area
- **Visuals 6 (+1)**: day light, haze, neon signs and a bridge overhead make the avenue frame read as a city, not a toy-box. Not more: the hero and cars are the same low-poly, props are sparse on sidewalks, no HIGH frames were judged.
- **Animation / feel 6**: unchanged; no new character or vehicle animation this wave. Stills only.
- **Controls 7 (+1)**: the combat frame is calmer (about 10 discs), tray folds itself, 44 px map buttons, 6 of 6 touch audits pass. Not higher: the heli / plane and tank HUDs still show 8 to 10 discs, no flick or multi-touch run.
- **Combat 7**: all 10 bosses lose 24 to 67 % in 12 s, gunship fixed, 69 foes drop in about a second. Held: smelter / colossus soft, no new weapons, mostly the same shoot-and-run loop.
- **Vehicles 7**: sedan drive and the flights run clean on this build (305 m, 22 m/s; 400 m climbs in 23 s over city / mountain / river), but nothing changed in handling; the drive frame shows a car with a plain HUD.
- **World 6 (+1)**: first new world content in 10 waves (sky bridges, mood). Not higher: same districts, one new set-piece type.
- **Missions 7 (+1)**: two whole jobs fought through by finger with real payoff and streak, plus a new job kind with a dump explosion. Not higher: FIRESTORM is the existing fight plus a timed fuse; only 2 of the 17 job kinds were played.
- **Audio 6 (+1)**: a real mix was captured and balanced (steps over score, blasts 15 dB over, ducking, no clipping). Not higher: nobody has listened, music and ambience variety unknown.
- **Stability 8 (+1)**: 14 rendered and headless runs, all RESULT PASS, 0 script errors, 0 material errors, 0 RID leaks, orphans 0, MED 79 foes completed without a crash. Not 9: HIGH, perf gate and CI not run here, one ObjectDB warning in the mission run.
- **Store 6 (+1)**: fresh profile reaches title, PLAY, training, jobs, goals and an autosave without a block, with a graphics notice at first launch. Not higher: store listing assets, rating, privacy, onboarding length for a full hour and low-end device testing were not seen.

## Lowest areas
World, Visuals, Audio, Store, Animation: 6 each (Controls, Combat, Vehicles, Missions 7, Stability 8).

## Top 3 gaps to reach 8/10
1. **A world and hero worth looking at (Visuals 6, World 6, Animation 6)**: bridges and haze helped, but props, hero / car / civilian models and gait are still low-poly and stiff; add a second district or set-piece type, denser sidewalk life and a hero / vehicle model pass, shown in plain frames at LOW and HIGH (the HIGH probe still has to be run in parts).
2. **Heard and varied (Audio 6, Store 6)**: have the mix wav actually listened to and add ambience / music variety by district and a mix per vehicle; for the store, run a true 60-minute fresh-profile first hour, a low-end perf gate and the store-facing assets (icon, rating, privacy).
3. **More than one fight (Missions 7, Combat 7, Vehicles 7, Controls 7)**: play more of the 17 job kinds through by finger (a driving job, an air job), give FIRESTORM a verb of its own beyond shooting, make smelter / colossus bosses as soft as the rest, and trim the heli / tank HUD the way the on-foot HUD was trimmed.
