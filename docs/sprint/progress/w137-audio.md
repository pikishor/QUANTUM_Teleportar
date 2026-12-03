# Wave 137 audio: every finding of the audio audit

Source: `docs/sprint/audit_w137/audio.md` (18 findings: 4 broken, 8 poor, 6 polish). All 18 are fixed in game code. No limit was raised and no existing test was changed.

Tests (both new, both read what really plays, not flags):

- `godot/tests/test_w137_audio.gd` (63 checks, no game scene)
- `godot/tests/test_w137_audio_scene.gd` (71 checks: a real Player, VehicleManager, radio, vehicles and weapons; the touch checks send real `InputEventScreenTouch` events)

Run each as `flock /tmp/w137_godot.lock tools/test.sh tests/<name>.gd` from `godot/`.

## Findings

| # | Severity | Status | Test (block) | What changed |
|---|---|---|---|---|
| A1 | broken | FIXED | test_w137_audio `_a1_permission` | `permissions/vibrate=true` in both Android presets. The release gate no longer forbids VIBRATE and now FAILS a preset without it. The shortest pulse sent is 18 ms (`UiSettings.MIN_MS`; it was 10, and the engine rumble 12). The privacy policy draft names the permission. |
| A2 | broken | FIXED | test_w137_audio `_a2_layers` | `hit_kill` has its own family (priority 3, no gap), so the kill thock plays on top of the hit tick. `impact_glass` has its own family too, so the glass of a hard crash plays on top of the metal. |
| A3 | broken | FIXED | test_w137_audio `_a3_engines` | The engine loop players are built from `AudioDirector.ENGINE_VARIANTS` (rotor, prop and jet were missing), and the same list silences the other families. Tyre squeal is off for aircraft and boats. |
| A4 | broken | FIXED | test_w137_audio_scene `_radio_and_score` | The radio never stops the score any more. `Sfx.radio_on_air` holds the score silent while it keeps running; when the radio stops the score is simply there. Checked through death, respawn, leaving the car and the menu. |
| A5 | poor | FIXED | test_w137_audio_scene `_radio_and_score` | `Sfx.score_over_radio()`: a wanted level, a chase, a boss, the menu, death and win music play over the radio (the radio steps back to -60 dB), stings included. No automatic tune-in in tanks, helicopters and planes. The OFF choice is saved (`UiSettings.radio_off`, settings file section `audio`). |
| A6 | poor | FIXED | test_w137_audio `_a6_surfaces` | Steps and landings follow `Sfx.natural_surface(pos)` (from `TerrainWorld.surface_at`) outside the city: grass, dirt, sand, snow, rock. 15 new step files and 10 new landing files. City roofs and streets sound as before. |
| A7 | poor | FIXED | test_w137_audio `_a7_ambience` | `Sfx.city_k` (distance from the city and height) scales the traffic bed, the city hum and the far gunfire timer. A new `nature_leaves` bed and more wind take over in the land. The rain bed no longer turns to metal on hills (it follows the A6 surface). |
| A8 | poor | FIXED | test_w137_audio_scene `_hull_hits` | A hit on the driven vehicle plays `impact_metal` (plus `impact_armor` for a heavy one) at the vehicle, shakes the camera and buzzes (`GameFeel` profiles `vehicle_hurt`, `vehicle_heavy_hurt`), throttled to one reaction per 0.12 s. |
| A9 | poor | FIXED | test_w137_audio_scene `_vehicle_weapons` | `WeaponAudio.vehicle_fire(kind, pos, own)` with sets for cannon, autocannon, MG, rocket, missile, bomb and flare (the recordings that were already in the pack). All seven call sites use it. The hero's own weapon also gets the mechanism, the tail and a haptic kick (automatic guns on every third round). |
| A10 | poor | FIXED | test_w137_audio `_a10_a13_crashes`, test_w137_audio_scene `_crash_sites` | `Sfx.crash_at(pos, sev, kind, driven)` picks bump, crash, metal and glass by severity, `air_crash` for aircraft and `tyre_burst` for blow-outs. 17 call sites that played the hit-marker tick now use it (the 9 audited ones plus near and road traffic, both stunt landings, the cargo crate and street furniture). |
| A11 | poor | FIXED | test_w137_audio `_a11_emitters`, test_w137_audio_scene `_flyby` | The three traffic emitters take the engine loop of the vehicle's family (rotor, prop, jet, heavy, bike, hover) and keep a hovering aircraft and an idling crewed tank audible. Two new 3D emitters follow the two nearest flights of `AirTraffic`. |
| A12 | polish | FIXED | test_w137_audio_scene `_radio_and_score` | A pause keeps `radio_on_air`, so the score does not come up under the pause menu and is not restarted on resume. |
| A13 | polish | FIXED | test_w137_audio `_a10_a13_crashes`, test_w137_audio_scene `_touch`, `_crash_sites` | The hero's own crash buzzes by severity, a hard landing buzzes, every touch button press gives an 18 ms tick (FIRE excepted, it kicks with each shot). The `explosion` profile now fires when the hero stands in a blast. The dead `sprint` profile is removed. |
| A14 | polish | FIXED | test_w137_audio_scene `_touch` | The touch HORN calls `Sfx.horn()`: one blast per 0.9 s and the traffic hears each blast once. Checked with five real touch taps. |
| A15 | polish | FIXED | test_w137_audio `_a15_enemy_steps` | Enemies on foot within 24 m are heard walking: quiet positional steps in their own low-priority family `estep` (2 voices), so they never take the hero's step voices. Drones make none. |
| A16 | polish | FIXED | test_w137_audio_scene `_world_cues`, test_w137_audio `_a3_engines` (hull wash) | New cues: a blip on every spoken citizen line, a building door for entering and leaving interiors, the garage shutter, the spike strip unrolling, the walker tank's footfalls, the amphibious hull entering and leaving water, start, checkpoint, finish and cancel of the boat run, and a `hull_wash` loop that follows a boat's speed. |
| A17 | polish | FIXED | test_w137_audio `_a17_voices` | 20 positional voices on MED and HIGH, 12 on the LOW tiers (`Sfx.voices_3d()`). A blast beyond its 3D range queues a `distant_boom` that arrives at the speed of sound (up to 1500 m). A priority-4 voice is never taken by a lesser sound (it already was not; now a test holds it). |
| A18 | poor | FIXED | used by every block above | `Sfx.voice_playing(prefix)` reads the pool voices, the loops and the emitters. `Sfx.started(prefix, only_3d)` counts voices that really started (a sound dropped by its gap, cap or a full pool does not count). The A1 preset check is in `_a1_permission`. |

## Notes

- New sounds: 38 mono OGG files, 328 KB, all synthesised by `godot/tools/audio/make_w137.py`. The audio folder is 26.6 MB (budget 27 MB in `test_audio_budget2`, not changed).
- Node count: 10 more audio players in `Sfx` (8 positional voices, 2 fly-by emitters) plus 7 loop players.
- Door cue: the test checks the two calls in `interior_gameplay.gd` and that the sounds play; it does not walk through a real door (that needs the whole city scene).
- Nothing here was heard on a phone. VIBRATE, the 18 ms minimum pulse and the new mix levels need a check on the device.
- Old code: both new tests were run against the code before the wave and fail there (they stop at load with a parse error, the first missing name is `WeaponAudio.VEHICLE_ARMS`). So they fail as a whole on the old code; the fixes were not switched off one by one, so a single check was not proven to fail alone.
- Related tests run green with the new code: test_audio, test_audio_budget2, test_audio_depth, test_audio_pass2, test_audio_real_samples, test_audio_redesign, test_audio_v3, test_weapon_audio_v3, test_controller, test_game_feel, test_radio_ui, test_vehicle_logic, test_cars_world_scale, test_music_midi, test_controls_w118, test_vehicle_roster, test_touch_audit (failed once, then passed twice in a row and on the old code: a flake, not looked into further).
- test_vehicle_overlap is red (0.32 s overlap). It is the known red of the audit (stability.md #14); it was not run on the old code in this wave.
