# Wave 140 store readiness: progress

Source: `docs/sprint/score_w139.md` section 10 (Store-readiness 4): "no hosted privacy URL, no store-size screenshots, the AAB base over 200 MB".
No earlier work for this area was found in the cut-off worktrees (`wf_1e58e665-9ed-1` holds controls, `-2` holds visuals), so this started from origin/main.
One new test, `godot/tests/test_w140_store.gd` (86 checks; the ABOUT part presses the real main scene at 844x390 with `InputEventScreenTouch`).
No asset was compressed, scaled, re-imported or excluded. No limit raised, no test weakened. No keystore, password or secret read or written.

| # | Gap | Result | Test |
|---|---|---|---|
| 1 | AAB over Play's 200 MB base-module limit; the game is planned at 2 GB+ | FIXED in the build scripts, NOT YET PROVEN by a real bundle (see below). Finding: Godot 4.6 already writes the whole exported project into one install-time asset pack (`assetPackInstallTime`) for an AAB, so the base module holds the engine only; the old note that the base was over 200 MB counted game content against it. What was missing is more than one pack: a pack stops at 1.5 GB. New `godot/tools/release/asset_packs.py` + `asset_packs.json`: `install` patches the engine's Gradle template (settings.gradle, build.gradle), `split` (run by Gradle itself when it starts, after Godot has written the files) sorts the export into install-time packs `qtTextures`, `qtModels`, `qtAudio`, `qtWorld` by the source path of each imported file and opens `qtTextures2` ... when one reaches 1.4 GB, `check` fails a built bundle whose base is over 200 MB, whose pack is over 1.5 GB, whose install-time packs are over 4 GB together or whose game files sit in the base, `plan` prints the pack sizes from the current import. `export_android.sh aab` runs install, export, check; `check_release_ready.sh --built` fails on the same check | P1 to P5, G1 |
| 2 | Fast-follow packs | NOT BUILT, on purpose. Install-time packs are read through Android's asset manager like the base, so `res://` works with no code and no INTERNET permission. Fast-follow needs the Play Core library and network use in the game; the tool refuses that delivery type instead of producing a bundle the game cannot read. Install-time packs cover 4 GB | P3, P4 |
| 3 | No hosted privacy policy | FIXED as a page, the owner must switch hosting on. `docs/privacy/index.html` is built from `docs/PRIVACY_POLICY.md` by `godot/tools/release/make_privacy_page.py` (no script, no outside request, owner notes left out; `--check` and the release check fail when they differ). `docs/.nojekyll` added. With GitHub Pages on for `/docs` of `main` the address is https://pikishor.github.io/QUANTUM_Teleportar/privacy/ | P6 |
| 4 | No in-app link | FIXED: `AboutScreen.PRIVACY_URL` is that address; ABOUT shows a PRIVACY POLICY button on every page (it was page 1 only, and hidden while the URL was empty); a tap hands the address to the browser. At 844x390 the button is on the screen, finger sized and over no other button | P7 (real finger) |
| 5 | No store-size screenshots | FIXED as a script plus one set: `godot/tools/release/store_shots.sh` renders the game itself (HIGH tier, phone HUD) at 1920x1080 (Play phone), 2560x1440 (Play tablet), 2868x1320 and 2778x1284 (iPhone), 2752x2064 (iPad); 8 spots a set; PNG, RGB, exact size checked; a frame the visual check fails makes the script exit 1. The `play_phone` set is committed in `docs/store/screenshots/play_phone/` | P8; the run below |
| 6 | Docs | `docs/RELEASE.md` section 11 rewritten for the pack split; `docs/store/README.md`, `LISTING.md` and the owner notes of the policy carry the URL and the steps | P6 |

## Runs
- `python3 -I godot/tools/release/asset_packs.py plan` on this import: assetPackInstallTime 25.4 MB, qtAudio 26.9 MB, qtModels 26.7 MB, qtTextures 417.7 MB, together 496.7 MB (limits 1500 a pack, 4000 together). This counts every phone texture format the import holds, so it is an upper bound.
- The Gradle snippet was run in Gradle (the sandbox's `/opt/gradle`, offline) on a stand-in project with empty modules: it calls the tool, includes the packs and hands the list to `build.gradle`. The Android Gradle plugin itself was not run.
- `store_shots.sh play_phone`: 8 of 8 frames PASS the visual check, about 5.5 minutes on lavapipe, 1920x1080 RGB PNG.
  Two faults of the first try were fixed before the commit: the frames showed the desktop HUD with keyboard hints (now `--touch`), and a second contract put "CONTRACT FAILED ABANDONED" over a frame (one contract spot only). The title spot was dropped: the bot's menu state leaves the touch controls drawn behind the title, which the real title does not show.
- Tests: see the table at the end of this file.
- Perf: not re-measured. The only change inside the game is one more button on the ABOUT screen; nothing is added to a play scene, so draws and triangles are as on main.

## NOT fixed / not proven
- **No AAB was built.** The sandbox has no Android SDK and no export template. The file sorting, the Gradle patch and the bundle check are tested on stand-ins. Two things only a real build and a phone show: that the Android Gradle plugin accepts the extra modules as patched, and that Godot finds files that sit in a second install-time pack (expected: install-time packs are merged into the app's asset manager, which is how Godot reads `res://` on Android). First step for the owner: Android workflow with "release" ticked, read the `asset packs:` lines and the check, then install from the internal testing track.
- GitHub Pages is a repository setting; it was not switched on from here, so the URL answers only after the owner does it (Settings, Pages, branch `main`, folder `/docs`). Until then the in-game button opens a page that is not there yet. The sandbox proxy could not reach github.io to look.
- The policy still has the three publisher fields in brackets; they show on the hosted page until the owner fills them in and re-runs `make_privacy_page.py`.
- Only the Play phone screenshot set is committed (26 MB). The Apple and tablet sets are one command each; they were not rendered here (time on the shared machine). All frames come from a software renderer; a real GPU gives better ones.
- Still open from W139 section 10 and not in this task: publisher fields, trailer and key art, pinned target SDK, signed build, device QA, localised touch labels.

## Tests run (headless, one at a time under `flock /tmp/w137_godot.lock`)
| Test | Result |
|---|---|
| `tests/test_w140_store.gd` (new) | PASS |
| `tests/test_w138_store.gd` | PASS |
| `tests/test_w137_ui_menus.gd` | PASS |
| `tests/test_touch_audit_menus.gd` | PASS |
| `tests/test_release_prep.gd` | PASS |
| `tests/test_haptics_permission_w137.gd` | PASS |

The full suite was not run here (shared machine). The new test fails on the code before the wave: the three tools, the page and the `about_privacy` button did not exist and `PRIVACY_URL` was empty.

## Checker (wave 140)
Reviewed the diff of 86c84ade against origin/main 0e75a291 and ran the tests under `flock /tmp/w137_godot.lock`.

Fixed (commit 3496ba9a):
- `asset_packs.py check` did not do what the log and `docs/RELEASE.md` said for "the game's files sit in the base module": it failed only a bundle with no asset pack at all. A bundle with packs and part of the exported project left in `base/assets` passed. It now fails on any `base/assets/.godot/...` file or `base/assets/project.binary`. New check in `test_w140_store.gd` (P3 "packs AND game files in the base module"), which fails on the builder's tool.

Runs:
| Run | Result |
|---|---|
| `tests/test_w140_store.gd` on this branch | PASS, 87 checks |
| `tests/test_w138_store.gd`, `tests/test_w137_ui_menus.gd` | PASS |
| `tests/test_w140_store.gd` on origin/main (only the test file added) | FAIL: 13 of 19 checks fail, then the script stops at line 170 (no `asset_packs.json` to read). So P1 and P2 are shown failing; P3 to P8 are not reached on the old tree |
| the same test with only `scripts/ui/about_screen.gd` taken from origin/main | FAIL, 5 of 75: P6 `PRIVACY_URL` is empty (3 checks), P7 no PRIVACY POLICY button on the first page and on the policy page. This is the proof that the touch part fails on the old ABOUT screen |

Not run by the checker: `test_touch_audit_menus`, `test_release_prep`, `test_haptics_permission_w137`, the full suite, the perf report (the lock queue on the shared machine was 20 to 30 minutes a turn; the only in-game change is one HUD button on ABOUT, drawn only while ABOUT is open). `store_shots.sh` was read, not re-run; the 8 committed frames were not looked at again.

Read and agreed with: Godot 4.6 writes an AAB export into `assetPackInstallTime/src/main/assets`, so the base module holds no game file; the old "base over 200 MB" note was wrong. Still unproven, as the builder says: no AAB was built, so the Gradle patch with real extra pack modules and reading from a second install-time pack on a phone are untested. The privacy URL answers only after the owner turns on GitHub Pages.
