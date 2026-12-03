GOAL: wave 137 controls: fix every finding of docs/sprint/audit_w137/controls.md (15 findings, touch only, 844x390), each with a test that fails on the code before.

FINDINGS (FIXED = game code changed and a test that fails on the old code; the old-code run is HEAD 68558700 with only the new test files copied in):

1. FIXED. QUANTUM PAD list could not be scrolled, hidden rows fired. scripts/ui/touch_buttons.gd: a point outside a clipping ancestor is no button (clipped_out / seen_rect),
   a press inside a ScrollContainer becomes a scroll after 16 px (no press on lift). Test tests/test_w137_touch_scroll.gd. OLD: FAIL 4 of 10 (hidden row teleported the hero 2613 m).
2. FIXED. LEFT HAND: MORE on the minimap, top row over the left HUD. touch_controls.gd centre_at: the top rows are not mirrored, the MORE cluster shifts 110 px clear of the
   mirrored chips; touch_down tests the buttons BEFORE the minimap and the FPS strip. Test tests/test_w137_touch_layout.gd (block 2). OLD: FAIL (MORE at (178,118) in the minimap, the tap opened the map; the whole file: 25 of 58 fail).
3. FIXED. No aim on foot outdoors. New AIM edge chip on the street (tap = latch, the scope stays; next tap lets go; a hold aims while it lasts; the latch drops in a car /
   when the chip goes). It shows with a SCOPED weapon in hand (the weapons that could not be aimed at all: aimed view of 36 degrees or less), or with every weapon when
   the player sets OPTIONS > CONTROLS > TOUCH > AIM BUTTON ALWAYS: a default play frame must stay at its 16 controls (tests/test_hud_declutter.gd MAX_CONTROLS, not
   raised). Test tests/test_w137_touch_play.gd (block 3). OLD: FAIL (no AIM control on screen).
4. FIXED. QUANTUM TELEPORT could not be aimed on touch. (a) ONE gesture through the wheel: the thumb goes down on ABILITY, slides to the QUANTUM TELEPORT disc and rests
   there 0.45 s: the wheel closes, that finger holds blink (aim), looks, and the lift teleports. (b) A finger put down on the disc of a wheel a tap left open does the
   same. (c) A TELEPORT edge chip of its own (hold = aim, the same finger looks, lift = go; a quick tap is the beacon) when the player sets OPTIONS > CONTROLS > TOUCH >
   TELEPORT BUTTON ON (off by default: the 16 controls of the default frame). Test test_w137_touch_play.gd (block 4: all three). OLD: FAIL (beacon thrown, no aim).
5. FIXED. Holding FLY showed the debug FPS box, which ate FLY and changed the tier. The hot corner arms only on a press that hit NO button; the readout is a strip
   (16,166) 600x52 clear of every button's answering area; buttons are tested before the strip, so a press on a button never reaches it (a short tap on the SHOWN readout itself
   still cycles the tier, as tests/test_touch.gd, test_stability.gd and test_benchmark_mode.gd hold).
   Test test_w137_touch_play.gd (block 5). OLD: FAIL (readout up after a 0.9 s hold on FLY, tier 2 -> 3, FLY dead).
6. FIXED. BUTTONS size grew discs but not spacing. size_factor clamps every button to the room its neighbours leave (drawn shapes never touch, SIZE_GAP 3 px), button_under
   picks the button whose drawn edge is nearest when two answering areas hold the finger. Test test_w137_touch_layout.gd (block 6: 140 % and 80 %, every mode of the table,
   both hands, and a real finger at 80 % of JUMP's radius toward FIRE). OLD: FAIL (FIRE over JUMP by 5 px, the finger fired; FLY 42 px at 80 %).
7. FIXED. AIM was hold only and froze the view. A finger on AIM / TELEPORT / UP / DOWN / JUMP in the air also drives the look; AIM latches on a tap.
   Test test_w137_touch_play.gd (block 7). OLD: FAIL (yaw 0.000 -> 0.000, no latch).
8. FIXED. Hints named buttons the phone lacks. first_use.gd / story_data.gd touch lines rewritten to the real labels (TAP AIM TO AIM, and the AIM hint waits for a frame that has an AIM button; ABILITY: HOLD ON QUANTUM TELEPORT;
   ABILITY: PICK ENTANGLE / SUPERPOSITION / COLLAPSE; TAP CROUCH BEHIND COVER; TAP ENTER TO GET IN; ABILITY: TAP QUANTUM TELEPORT FOR A BEACON / AGAIN TO JUMP; WALK TO THE CAR AND
   TAP ENTER), each with `btn`; the named button has a slow amber ring while the hint is up (TouchControls.hint_action, FirstUse.button, Tutorial.button). Spanish and Hindi
   added. Test tests/test_w137_touch_hints.gd. OLD: FAIL 27 of 73.
9. FIXED. Any joypad-like device hid the touch buttons. controller_input.gd: only a device the engine has a mapping for is adopted; the controller UI comes on a button PRESS
   of such a device or on a stick / trigger pushed past 0.8 after it was seen at rest (a button or axis that is "down" from the moment the device shows never counts; an axis
   event alone never switches); OPTIONS > CONTROLS > TOUCH > KEEP TOUCH BUTTONS refuses the controller UI outright. The finger that takes the screen back presses its
   button with the same tap. Test tests/test_w137_pad_phantom.gd. OLD: FAIL 11 of 16.
10. FIXED. OPTIONS > CONTROLS on a phone. controls_screen.gd: TOUCH tab (first on a touch device), no KEYBOARD tab on a touch-only device, MOVE BUTTONS editor (drag a
   button with a finger; per-slot offsets saved in settings [controls] touch_offsets, at most 260 px; a drop that touches another button, PAUSE, the minimap, the screen edge
   or the middle of the screen goes back with NO ROOM THERE; modes ON FOOT / CAR / TANK / AIRCRAFT; RESET; DONE), RESET PLACES, KEEP TOUCH BUTTONS, AIM BUTTON
   (SCOPED / ALWAYS), TELEPORT BUTTON (OFF / ON); the row's hint says
   what the device gets (OptionsScreen.hint_of). Test tests/test_w137_controls_touch.gd. OLD: FAIL 10 of 12 (the old hint, a KEYBOARD tab, 12 PRESS A KEY rows, no TOUCH tab).
11. FIXED. Menu targets under 44 px: KNOWN_SMALL is {"title": 0, "pause": 0} in tests/test_touch_audit_menus.gd and the audit passes with 0 findings. Re-laid on an 82 px
   pitch: OPTIONS (options_screen.gd: ACCESS band 98 px over rows 82 px apart; GRAPHICS: the tier card keeps 122 px in the left column over three rows, the four chips are one row over four rows in the right column), CONTROLS (own cell_rect, PITCH 82), the Arsenal filter and class rows
   (arsenal.gd FILTER_Y 90, CLASS_Y 172, arrows 78 wide, LIST_Y 254: the list shows two full rows and a part of the third), the loadout quick slots (gear_screen.gd
   ROW_LOAD_Y 438), the twelve accent swatches (look_screen.gd: showcase 64 px narrower, swatches 82 px apart). OLD: FAIL (title 38, pause 74 against the pin of 0).
12. FIXED. A state change dropped the fingers. touch_controls.gd _on_state: leaving play lets the ACTIONS go and keeps the finger roles; back in play the stick and
   FIRE / move buttons are pressed again. Test test_w137_touch_play.gd (block 12). OLD: FAIL (stick and FIRE dead until lifted).
13. FIXED. HUD SIZE 0.8 shrank the play buttons under 44 px. touch_scale never goes under 100 % of the base scale (HUD SIZE below 1 no longer shrinks the touch buttons),
   and hit_radius_at has a floor of 22 real px. Test test_w137_touch_layout.gd (block 13). OLD: FAIL (16 faults, 25 with MORE open).
14. FIXED. ULT / GADGET overlap in MORE: the nearest-edge pick of finding 6. Test test_w137_touch_layout.gd (block 14: no drawn overlap with ULT and GADGET up, a finger on
   the rim of ULT toward GADGET is ULT's). OLD: FAIL (no nearest pick).
15. FIXED, with one part NOT done. The PAUSE and minimap presses are marked handled; the Hud ignores a menu press that arrives in the same frame as the PAUSE tap (a dummy
   menu button under PAUSE does not fire). Test test_w137_touch_play.gd (block 15). OLD: FAIL (the press reached the scene, the menu button fired).
   NOT DONE: menus still act on finger DOWN (no slide-off cancel), and the guard is the same frame, not 0.2 s: a 0.2 s guard dropped the RESUME tap of a fast player
   (test_touch_audit failed 7 checks with it). Acting on release in every menu is a change of all menu input and of about 40 tests; left for its own task.

EXISTING TESTS WHOSE ASSERTIONS CHANGED (each because an audit finding asks for the opposite of what the old line held):
- tests/test_touch_audit_menus.gd: KNOWN_SMALL 38 / 82 -> 0 / 0 (finding 11: tighter).
- tests/test_weapon_cards.gd: the walk guard of the list loop 60 -> 160 views (the list shows 2 full rows now, a view moves one row; the check itself is unchanged).
- tests/touch_audit_lib.gd: reads TouchControls.draw_radius / hit_radius (what is really drawn and what really answers), skips node controls that are clipped out of sight,
  and lets go of a latched AIM with a second tap.
No limit was raised. No test was skipped.

OTHER:
- The edge chips are drawn as ONE sprite now (TouchControls.chip_sprite) instead of a StyleBoxFlat each: the two new chips (AIM, TELEPORT) would have added 2-3 canvas draws to
  every frame on foot (measured, BOT_TOUCH=1 tools/perf_report.sh 0 1: see TESTS AND PERF).
- UiSettings: touch_always, touch_aim, touch_teleport, touch_offsets ([controls] in the settings file, offsets sanitised on load).

OPEN PROBLEMS (found, not fixed):
- HUD SIZE above 1.0: the left chip column stands under the grown minimap's corner (the buttons win the press now, the picture overlaps).
- The MOVE BUTTONS editor has little room for the MORE cluster (ALT, MELEE, THROW, CALL have no free place in any direction: the editor says NO ROOM THERE); FIRE, JUMP, the
  stick-side chips and the context buttons can be moved.
- The touch button labels are drawn in English in every language (before this wave too): the Spanish and Hindi hints keep the button's word as it stands on the screen (AIM, CROUCH, ENTER, ABILITY, TELEPORT).

LAST RUN OF THE TESTS (each under flock /tmp/w137_godot.lock, on the final code):
PASS: test_w137_touch_play (52 checks), test_w137_touch_hints, test_w137_touch_layout, test_w137_controls_touch, test_w137_pad_phantom, test_w137_touch_scroll, test_touch (not
changed against the code before: a short tap on the SHOWN readout still cycles the tier), test_touch_audit, test_touch_audit_menus (KNOWN_SMALL 0 / 0), test_touch_audit_screens,
test_stability, test_benchmark_mode, test_options, test_streets_interiors_options, test_weapon_cards, test_controller, test_controls_w118, test_tutorial, test_touch_buttons_r7,
test_perf_overlay, test_quantum_teleport, test_menu_declutter, test_menus_map_quality, test_hud, test_arsenal_w128, test_scope_view_w114, test_aim_assist, test_menu_cut,
test_demo_menu, test_hud_followups, test_hud_gameplay, test_world_hud, test_airlook_w128.
FAIL, NOT OF THIS WORK: test_hud_declutter, 1 of 93 checks ("a parked car can be placed next to the hero": VehicleManager.spawn_parked returns null, the vehicle cap is full).
The same check fails the same way on the code before this wave (68558700, run from a clean copy). Its 16-control check (MAX_CONTROLS, not raised) passes. Left to the vehicles area.
The full suite and the perf report were not run again in this session (shared machine: only the tests above).

CHECKER (wave 137, after 67c55b57): no game code or test changed by the checker.
- Each of the six new tests was run again on the final code and on a plain copy of 68558700 (scripts compared file by file: identical but for terrain/vegetation_world.gd, a leftover no control code reads) with the six test files copied in (each under flock /tmp/w137_godot.lock).
  NEW: all six PASS. OLD: scroll FAIL 5 of 12, layout FAIL 25 of 58, play FAIL 21 of 41, hints FAIL 28 of 77, pad_phantom FAIL 11 of 16, controls_touch FAIL 15 of 18.
  Every old failure is a real check that failed (no script or parse error), and the failed lines cover findings 1 to 10 and 12 to 15.
- Finding 11: test_touch_audit_menus PASS on the final code with KNOWN_SMALL 0 / 0 (not run on the old code: the pin was 38 / 82 there, so 0 / 0 fails by the old count).
- Also PASS on the final code: test_touch_audit, test_touch, test_weapon_cards, test_options, test_controller, test_tutorial.
- test_hud_declutter: FAIL 1 of 93 ("a parked car can be placed next to the hero") on the final code AND the same on the clean 68558700: not of this work.
- Changed existing tests read: KNOWN_SMALL tightened; test_weapon_cards only a loop guard (60 -> 160), the assertion is the same; touch_audit_lib reads the real radii and skips
  rows a list clips. No limit raised, no check removed.
- Not run by the checker: the full suite, the perf report (the one-sprite chip claim is not measured again), the other tests of the builder's list.
