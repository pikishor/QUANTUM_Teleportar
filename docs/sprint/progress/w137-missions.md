# w137 missions: progress

Source: docs/sprint/audit_w137/missions.md (21 findings). All 21 are fixed. Every fix has a check that fails on the old code. Run the old code with `W137M_OLD=1` (scripts/missions/w137m.gd). The check names below are the TestLib labels. Labels marked `[old fails]` fail under the old switch.

New tests (godot/tests):
- `test_missions_w137.gd` (A): live-scene and logic checks. 40 checks; 27 fail on the old code.
- `test_missions_w137_b.gd` (B): UI through real touch events (tests/w116_fingers.gd). 32 checks; 14 fail on the old code (a 15th is not reached there).
- `test_missions_w137_c.gd` (C): death and retry on the real scene. 8 checks; 3 fail on the old code.

| # | Finding | Status | Test (check) |
|---|---|---|---|
| 1 | CONTINUE resumes a retired campaign chapter | FIXED | test_missions_w137 "#1 CONTINUE after quitting a board mission: free roam, no retired campaign chapter resumed" + "#1 no SECTOR win screen is armed" |
| 2 | Story chapter / sector never advance | FIXED | test_missions_w137 "#2 four story missions done: sector N, the DEPOT safehouse opens" + "#2 the VAULT heist and the TURF side job open with the story" |
| 3 | NEW GAME wipes the save with one tap | FIXED | test_missions_w137_b "#3 one tap on NEW GAME erases nothing", "#3 the button asks for a second tap", "#3 the old save is kept as save.cfg.old" |
| 4 | ARENA from the title wipes the save | FIXED | test_missions_w137_b "#4 ARENA from the title keeps the campaign's credits" |
| 5 | Cleared alien sites reset on CONTINUE | FIXED | test_missions_w137 "#5 a cleared alien site stays cleared after CONTINUE" |
| 6 | Result card leaves out board pay | FIXED | test_missions_w137 "#6 the result card counts the board's pay" |
| 7 | HERO MODE turns weapon rewards into cash / blocks buys | FIXED | test_missions_w137 "#7 HERO MODE: mission 2 still grants its weapon" + "#7 HERO MODE: an unowned weapon can still be bought" |
| 8 | Waypoint never clears, overrides mission route, persisted | FIXED | test_missions_w137 "#8 standing on your own waypoint clears it", "#8 accepting a mission gives the route back to the mission", "#8 your own waypoint is not kept across sessions" |
| 9 | Death respawns at city start; first-step retries do not return the player | FIXED | test_missions_w137_c "#9 he gets up on the street beside his death", "#9 the retried air step has him back at the airport", "#9 the step's plane waits near him" |
| 10 | Street jobs auto-start during a mission | FIXED | test_missions_w137 "#10 standing on a DELIVERY marker during a board mission starts no street job" |
| 11 | Idle steps re-anchored and auto-completed with full pay | FIXED | test_missions_w137 "#11 320 s idle on a step: it is not completed by itself", "#11 its goal is not moved and nothing is paid", "#11 SKIP STEP finishes the step without its 200 credit step pay" |
| 12 | Weapon hints name chapters / sector bosses; chapter-1 weapon drops after any mission | FIXED | test_missions_w137 "#12 a board mission does not drop the 'chapter 1' weapon", "#12 the weapon routes name story missions and bosses the game offers", "#12 finishing STORY MISSION 1 grants the revolver it names" |
| 13 | SKILL POINT / parts announced while tabs are cut | FIXED | test_missions_w137_b "#13 with a point to spend the hero hub shows the SKILLS tab (ALL EXTRAS off)" + "#13 a finger on SKILLS opens the skill tree". Parts toast is dropped while the craft tab is not offered. |
| 14 | DEMO writes into real side saves | FIXED | test_missions_w137 "#14 an outskirts find made in the DEMO is not in the real profile" + "#14 a treasure cache found in the DEMO is not found in the real profile" |
| 15 | NEW GAME / RESET leave side progress files | FIXED | test_missions_w137 "#15 RESET PROGRESS + NEW GAME: no outskirts find and no side file left" + "#15 the snake and stunt progress is forgotten too" |
| 16 | Outskirts fog markers cannot be discovered | FIXED | test_missions_w137 "#16 standing at the outskirts marker ... discovers it" (plus the guard "#16 a place 600+ m further out is not discovered with it") |
| 17 | Mission pins only set a waypoint; offers regenerate on the way | FIXED | test_missions_w137_b "#17 a finger on the offer's pin opens the board on it" + "#17 230 m later the board refreshes but keeps the routed offer" |
| 18 | Board cards that cannot start only play a deny sound | FIXED | test_missions_w137_b "#18 the card says why it cannot start" |
| 19 | Dropped mission opens the board at once | FIXED | test_missions_w137_b "#19 the full-screen board does not open in the same frame as the drop" |
| 20 | Touch HUD shows "SKIP STEP   K" | FIXED | test_missions_w137_b "#20 the touch HUD's plate reads '...', no keyboard 'K'" |
| 21 | Upgrades buy on a single tap; respec not saved | FIXED | test_missions_w137 "#21 the respec's credits are in the save file at once"; test_missions_w137_b "#21 a brush over the DAMAGE card buys nothing" (+ "#21 holding the card buys one level") |

## Design choices
- #2: one progression index. Story act = story missions done / 2, capped at 6. Finishing a story mission raises Progress.sector, unlocks it and sets Game.story's chapter. continue_game also catches up older saves.
- #9: death respawns at the nearest of: the nearest street point, owned safehouse doors, and SPAWN. A mission death restarts the step near its start. If the step needs a vehicle, that vehicle is provided.
- #11: auto-recover only on a detected failure (target lost, goal outside the play area, no goal, spawn failed). An idle player keeps only the SKIP STEP offer. A skipped or recovered step pays nothing.
- #12: MISSION routes are keyed to story mission index (StoryRunner finish). BOSS routes are keyed to real alien lair/crash boss kills. Custom (board/story) runs no longer trigger on_chapter_done.
- #14: while the DEMO is active, side saves are skipped (ProfileFiles.writable()), and they are reloaded from disk when the demo ends.
- #21: upgrade cards are press-and-hold (0.45 s, with a fill bar). A plain tap() in code is unchanged.

## Existing tests re-specified to the audited behaviour (not loosened)
- test_hud_gameplay.gd: NEW GAME now needs two presses (#3). The test presses twice and also checks that the first press only arms (credits kept).
- test_map_screen.gd: the fog is still saved; the waypoint is no longer expected to survive a session (#8).
- test_mission_guide.gd: an idle player is not auto-recovered (the offer stays, #11). Recovery is still tested through a real failure (goal moved outside the play area), and the goal is re-anchored.

Also run and passing: test_story_acts, test_demo_mode, test_campaign_runner.

## Checker pass

Every `[old fails]` check was run with `W137M_OLD=1` and on the new code: A 27 of 40 fail on the old code, B 14 of 32, C 3 of 8; all pass on the new code.

Found and fixed by the checker:
- #2: CONTINUE with a story progression past 0 played the retired campaign's "CHAPTER n" banner and ORACLE intro of that number, and its heat radio lines ("Glass District, shelter in place") played during play. CONTINUE now moves the chapter quietly in the live game and those lines stay silent past chapter 0. Checks: test_missions_w137 "#2 CONTINUE keeps the story's progression", "#2 that CONTINUE shows no banner or intro of the retired campaign's chapter", "#2 the retired campaign's chapter n radio line does not play at one heat star". The last two fail on the first w137 build (`W137M_QUIET_OFF=1`) and on the old code.
- #18: the builder's fix only sent a toast, which is not drawn over the board screen, and the cards were not grey. The board's head line now reads "CANNOT START   <reason>" in red and the cards are grey while nothing can start. Checks: test_missions_w137_b "#18 the board's own head line says why no card starts", "#18 the cards that cannot start are grey" (both through a real touch).
- #12: the check "finishing STORY MISSION 1 grants the revolver" passed on the old code for the wrong reason (the board mission had already dropped the revolver). It now takes the revolver away first and fails on the old code. Added a check that the BOSS route really grants its weapon ("#12 the BOSS route grants its weapon when a boss is down, not before"); this one tests WeaponLadder.on_boss_down directly, not the alien boss fight that calls it.

Left open (not bugs of this wave's fixes, for the owner to know):
- #2 makes the story chapter move from 0 up to 6 during THE LONG TOMORROW. Everything keyed to it follows: enemy health +10 % and damage +6 % per chapter, the enemy type mix, mission bonus. That is the audit's plan, but the perf death peaks were not measured at the higher chapters in this pass.
- #2 also opens EXTRAS > CHAPTERS after two story missions (it reads the same unlock count). It starts the old scripted campaign's chapters, as it always did for a save with two chapters unlocked.
- #9: a death far outside the city in free roam gets up at the nearest city street (the nearest street point is clamped to the city), which can still be far away. A mission death restarts at the step.
- #13: the SKILLS tab is offered only while a point is unspent; with all points spent the tab (and the respec in it) is hidden again unless ALL EXTRAS is on.

Regressions found by running the related tests, and fixed:
- #21 (hold to buy): test_touch_audit_menus failed, "the pause menu: no control is dead": a plain tap on an upgrade card did nothing at all. The hold now answers the finger with the tap sound the moment it starts; the card still buys only after the hold. test_touch_audit_menus is the check (it fails without the sound).
- The quiet CONTINUE passed a second argument to stand-in story nodes of tests (test_campaign_runner failed with a script error). The argument is now only passed when it is needed.

Also run and passing after these fixes: test_mission_board (the long one the builder skipped), test_story, test_hud_gameplay, test_map_screen, test_mission_guide, test_story_acts, test_demo_mode, test_campaign_runner, test_campaign_review, test_integ_w131, test_progress, test_rewards_progression, test_menu_cut, test_reset_progress_live, test_open_world_freedom, test_alien_world, test_shops_w122, test_skill_tree, test_sequel_mechanics, test_touch_audit, test_touch_audit_menus, test_title_buttons. Not run: the perf tests and the rest of the suite.
