# Wave 138 store readiness: progress

Source: `docs/sprint/score_w137.md` section 10 (Store-readiness 3) and `score_w136.md` section 10. One new test, `godot/tests/test_w138_store.gd` (78 checks):
file rules first, then the real main scene as an 844x390 phone, pressed with real `InputEventScreenTouch` events (tests/touch_audit_lib.gd).
No limit raised, no test weakened or skipped, no secret, keystore or password written anywhere.

| # | Gap in the score files | Result | Test |
|---|---|---|---|
| 1 | Version 0.1.0, code 1; `application/config/version` not set | FIXED: `config/version="1.0.0"` in project.godot is the source; the three presets carry 1.0.0 and code 10000 (iOS build number the same). One scheme in `tools/release/version.sh` (name / code / apply / check): CI code = 10000 + run number, untagged CI names are `1.0.0-dev.N` / `1.0.0-rc.N` read from the project, not a `0.1.0` written into the workflows. The export scripts write the CI's version into the workspace copy of project.godot too, so ABOUT and the store agree | S1 |
| 2 | ABOUT shows "VERSION" with no number at 844x390 | FIXED. Root cause: an unset `application/config/version` reads as "" (the engine knows the key), so the `"1.0"` fallback never applied. The setting is written now and `AboutScreen.version()` no longer trusts the default | S2 (ABOUT opened by a finger; the laid-out first page holds `VERSION 1.0.0`) |
| 3 | Privacy policy still a draft | FIXED as text: `docs/PRIVACY_POLICY.md` (renamed, final wording). One statement of the draft was wrong and is corrected: backup is off on Android only; on iPhone the save can be in the user's own device backup. The only open fields are the publisher's name, contact and date, in one block | S3 |
| 4 | In-game privacy page is a summary only | FIXED: ABOUT has a PRIVACY POLICY page (two screens at 844x390) with every section of the document, in English, Spanish and Hindi, before the licence pages | S3 (NEXT pressed by a finger until the page; sections and key sentences compared with the document; every line translated) |
| 5 | Vibration permission off (w136) | Already fixed in wave 137 (`permissions/vibrate=true`, both presets). Checked here: `UiSettings.buzz` and the engine rumble call `Input.vibrate_handheld`, both behind `s_vibration`; OPTIONS > CONTROLS > VIBRATION toggles it and HAPTICS sets the strength. Added: the presets may ask for VIBRATE and nothing else, INTERNET off, Android backup off (what the policy says) | S4, and a guard that taps the VIBRATION toggle with a finger (passes on the old code too: it is a guard, not a fix) |
| 6 | Splash | FIXED: the build opened on the engine's logo. `boot_splash/image` is the icon's symbol (`assets/icon/icon_fg_432.png`, no new asset in the pack) on the game's dark background | S5 |
| 7 | Icons, adaptive icon | Already in place (192 px, adaptive foreground / background / monochrome, 1024 px for iOS; test_release_prep). Added: the release check and the test now fail when a preset's layer file is missing | S5 |
| 8 | Orientation | Already sensor landscape (`window/handheld/orientation=4`); pinned in the test | guard in S5 |
| 9 | No store listing text, no rating questionnaire, no store art | FIXED as drafts: `docs/store/LISTING.md` (title, short and full description, Apple subtitle / promotional text / keywords, es and hi short descriptions; the stores' length limits are tested), `DATA_SAFETY.md`, `CONTENT_RATING.md`, `README.md` (state and open list), `art/icon_512.png` and `art/feature_1024x500.png` from `tools/release/make_store_art.py` | S6 |
| 10 | Release check does not know any of this | FIXED: `check_release_ready.sh` fails on a missing project version, a pre-1.0 version, a code under 10000, presets that differ, a missing splash, a missing icon layer, Android backup on, a policy that says DRAFT, a missing store kit file; it warns on the publisher fields and the empty privacy URL | S7 (also run on a copy with the old numbers: it must fail) |

## Not fixed (needs the owner, a device or a store account)

- Hosting the privacy policy and filling in publisher name, contact and date. `AboutScreen.PRIVACY_URL` stays empty; the button appears when it is filled in.
- Target SDK: not pinned. The Godot 4.6.1 template builds for API 35 (`tools/setup_android_sdk.sh`). Play may ask for a higher level by the time of the first upload;
  raising it needs `gradle_build/target_sdk` in the AAB preset, the matching SDK platform and a real signed build, and no Android build can run in this sandbox.
  The step is written down in `docs/store/README.md`.
- Screenshots (the 844x390 test size is wider than Play's 2:1 limit, capture at 1920x1080), trailer, artist-made key art. The feature graphic is a placeholder made from the icon.
- Submitting the rating questionnaire and the data safety form (drafts are in docs/store). The profanity answer needs a read of the story text by the owner.
- Real-device QA, haptics felt on a phone, the AAB size split (docs/RELEASE.md section 11).
- Spanish and Hindi full store descriptions (short descriptions only).
- `package.json` (the old web prototype) still says 0.1.0; it is not part of the Godot build.

## Checks run

- `tests/test_w138_store.gd`: PASS (78 checks). On the code before the wave (b05d08d9 with only the test file added): FAIL, 54 of 76 checks fail. S1, S2, S3, S5, S6 and S7 each have a failing check; S4 has none (it is a guard, see the checker section).
- Neighbours, all PASS: test_release_prep, test_release_workflows, test_haptics_permission_w137, test_w137_ui_rules, test_w137_ui_menus, test_w137_ui_touch, test_w137_audio,
  test_menu_cut, test_localisation_complete, test_localisation_depth.
- `tools/release/check_release_ready.sh`: 0 failures, 3 warnings (iOS team id placeholder, publisher fields, empty privacy URL).
- `PERF_CHECK=1 tools/perf_report.sh 0 1 2`: exit 0. LOW total draws 96 / 100, MED total triangles 278153 / 280000, HIGH 143 draws / 388410 triangles, all OK; the airfield views PASS on the three tiers. Nothing in this wave draws in play.
- Every Godot run went through `flock /tmp/w137_godot.lock`.

## Checker (wave 138)

Reviewed the whole diff against b05d08d9 and re-ran the tests, every Godot run under `flock /tmp/w137_godot.lock`.

- `tests/test_w138_store.gd` on this branch: PASS, exit 0.
- The same test file on a clean checkout of b05d08d9: FAIL, 54 of 76 checks fail. Failing checks per row: S1 10, S2 1, S3 17, S5 2, S6 16, S7 8, S4 0.
- S4 (VIBRATE the only permission, INTERNET off, Android backup off) passes on the old code: wave 137 had already set all three. It is a guard, not a fix.
  The builder's line "every S row with at least one failing check" was wrong and is corrected above, and in the test's header.
  The icon-layer line of S5 is a guard too; the two splash lines of S5 fail on the old code.
- Neighbours re-run, all PASS: test_release_prep, test_release_workflows, test_haptics_permission_w137, test_localisation_complete.
- `tools/release/version.sh check` and `tools/release/check_release_ready.sh`: 0 failures (warnings: iOS team id placeholder, publisher fields, empty privacy URL).
- Boot splash: the engine (4.6.1) reads the committed settings as `stretch_mode = 0`, so the 432 px symbol is shown at its own size, not stretched.
- Perf gate NOT re-run by the checker. The diff changes no scene, mesh, material or per-frame code (project settings, ABOUT text, strings, scripts, docs); the builder's run is the only one.
- The full suite was not run.

Changed by the checker: two comments only (the test header and the "word for word" comment in about_screen.gd: the page in the game is a shortened text with the same sections and key sentences, which is what the test compares). No code path changed, so the test was not run again after these edits.

Things for the owner to know that the builder did not flag:
- A release tag must be three numbers (`v1.0.1`, optionally `-suffix`). `version.sh apply` refuses `v1.0`, so the export step stops; before this wave any tag text was accepted.
- A local export with VERSION_NAME or VERSION_CODE set now rewrites `project.godot` as well as `export_presets.cfg` in the checkout. Do not commit that by accident.
- The boot splash image is stored raw in the pack by the exporter (about 64 KB more); no Android or iOS build could be made here to see the splash on a device.
