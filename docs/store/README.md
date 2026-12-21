# Store kit (waves 138, 140 and 146)

What is here, what the build already carries, and what only the owner can do. Release steps and signing: `docs/RELEASE.md`. No secret, keystore or password belongs in this folder or anywhere in the repository.

| File | What it is |
|---|---|
| `LISTING.md` | Title, short and full description, Apple subtitle / promotional text / keywords, category; length limits are tested |
| `DATA_SAFETY.md` | The answers for Google's Data safety form and Apple's App Privacy, tied to the export presets by a test |
| `CONTENT_RATING.md` | Draft answers for the IARC questionnaire and Apple's age rating |
| `art/icon_512.png` | Google Play icon (512 x 512, opaque), made from the game icon |
| `art/feature_1024x500.png` | Google Play feature graphic; a placeholder made from the icon until key art exists |
| `../PRIVACY_POLICY.md` | The privacy policy; the same text is in the game (EXTRAS, ABOUT, PRIVACY POLICY) |
| `../privacy/index.html` | The policy as a web page for GitHub Pages, built from the file above by `godot/tools/release/make_privacy_page.py`. URL: https://pikishor.github.io/QUANTUM_Teleportar/privacy/ (also behind the PRIVACY POLICY button in ABOUT) |
| `art/icon_1024.png` | App Store icon (1024 x 1024, opaque), the game's own launcher icon (wave 146) |
| `art/keyframe_1920x1080.png` | A real frame of the game (the wave 145 SKYWAY at dusk, HIGH tier, HUD off) made by `godot/tools/release/store_shots_w146.sh`; `make_store_art.py` builds the feature graphic from it (wave 146: no longer a flat placeholder) |
| `screenshots/play_phone/09_...12_*.png` | Four more Play phone frames of the current city (skyway noon and dusk, the avenue, the street at dusk), 1920 x 1080, HUD off, from `store_shots_w146.sh`. Play takes 2 to 8 shots: pick from the 12 |
| `screenshots/<set>/` | Store screenshots, made by `godot/tools/release/store_shots.sh` at the stores' sizes (`play_phone` is committed; the larger sets are made on demand) |

Art is rebuilt with `python3 -I godot/tools/release/make_store_art.py`.

## In the build (checked by `godot/tools/release/check_release_ready.sh` and `godot/tests/test_w138_store.gd`)
| Item | State |
|---|---|
| Version | `config/version="1.0.0"` in `project.godot`, the same in all three export presets, shown in ABOUT. Scheme and tool: `godot/tools/release/version.sh` |
| Version code | 10000 in the presets; CI builds use 10000 + the run number, so it rises with every upload |
| Package id | `com.quantumteleportar.app` (Android and iOS) |
| Launcher icon | 192 px legacy icon, adaptive foreground / background / monochrome (themed) layers at 432 px, 1024 px opaque icon for iOS |
| Boot splash | The icon's symbol on the game's dark background, not the engine logo |
| Orientation | Sensor landscape |
| Permissions | VIBRATE only. INTERNET off. Android backup off |
| Haptics | OPTIONS, CONTROLS, VIBRATION (on / off) and HAPTICS (light / normal / strong) |
| Architectures | arm64-v8a only (64-bit, as Play requires) |
| Target SDK | The engine template's own (Godot 4.6.1: compile and target API 35, see `godot/tools/setup_android_sdk.sh`). Not pinned in the presets. See "Open" below |
| In-game legal | ABOUT: version, credits, the engine's licence texts, the privacy policy in three languages |

## Open: needs the owner, a device or a store account
- Privacy policy: the page and the in-game link are in place. The owner turns on GitHub Pages once (repository Settings, Pages, "Deploy from a branch", branch `main`, folder `/docs`); the page is then live at https://pikishor.github.io/QUANTUM_Teleportar/privacy/. Fill in publisher name, contact email and date in `docs/PRIVACY_POLICY.md`, run `python3 -I godot/tools/release/make_privacy_page.py`, and paste the URL into both consoles. If the policy is hosted somewhere else, change `AboutScreen.PRIVACY_URL`.
- Target API level: Play raises the required level every year. Before the first upload, read the level Play Console asks for. If it is above 35, set
  `gradle_build/target_sdk` in the "Android AAB" preset and add the matching `platforms;android-NN` line to `godot/tools/setup_android_sdk.sh`, then run a signed build.
  This was not changed blind: no Android build can be run in the development sandbox.
- Screenshots: `godot/tools/release/store_shots.sh` captures 8 spots per set at 1920x1080 (Play phone), 2560x1440 (Play tablet), 2868x1320 and 2778x1284 (iPhone) and 2752x2064 (iPad). They come from a software renderer in the sandbox; before upload, run the script on a machine with a real GPU, pick the best 2 to 8 and add captions if wanted. Shots with the touch HUD taken on a real phone are a good addition.
- Trailer (optional on both stores), artist-made key art for the feature graphic.
- Rating questionnaire and the data safety form: submit them in the consoles from the two draft files here.
- Package size: `export_android.sh aab` now splits the game into install-time asset packs and checks the bundle against Play's limits (`docs/RELEASE.md` section 11). No bundle could be built in the sandbox: the first CI release build and an install from the internal testing track are the proof.
- A closed test on real phones, including a check that the haptics are felt.
- iOS: the team id in the preset is a placeholder; CI writes the real one from a secret.

## Wave 146: proof a reviewer can read
| What | Where | How to repeat |
|---|---|---|
| Short description (80 characters at most) | `LISTING.md`, "Short description" | length checked by `godot/tests/test_w138_store.gd` and `test_w146_store.gd` |
| Icon, feature graphic from a real frame, 12 Play phone screenshots | `art/`, `screenshots/play_phone/` | `godot/tools/release/store_shots.sh play_phone`, `godot/tools/release/store_shots_w146.sh` |
| Low-end perf gate (LOW+ and LOW at 844x390 with the touch layout, the Compatibility renderer, the CPU frame of a 12-enemy fight) | `docs/sprint/progress/w146-audio-store/lowend/lowend_gate.txt` | `godot/tools/w146_lowend_gate.sh <out_dir>` |
| A true 60-minute first hour of a fresh profile by finger | `docs/sprint/progress/w146-audio-store/hour/hour_timeline.txt`, `hour_summary.txt` | `godot/tools/w146_first_hour.sh <out_dir>` (about 25 minutes headless) |

The gate and the hour run on a software renderer / headless in the sandbox. They do not replace a closed test on real low-end phones (still open above).
