# Store kit (wave 138)

What is here, what the build already carries, and what only the owner can do. Release steps and signing: `docs/RELEASE.md`. No secret, keystore or password belongs in this folder or anywhere in the repository.

| File | What it is |
|---|---|
| `LISTING.md` | Title, short and full description, Apple subtitle / promotional text / keywords, category; length limits are tested |
| `DATA_SAFETY.md` | The answers for Google's Data safety form and Apple's App Privacy, tied to the export presets by a test |
| `CONTENT_RATING.md` | Draft answers for the IARC questionnaire and Apple's age rating |
| `art/icon_512.png` | Google Play icon (512 x 512, opaque), made from the game icon |
| `art/feature_1024x500.png` | Google Play feature graphic; a placeholder made from the icon until key art exists |
| `../PRIVACY_POLICY.md` | The privacy policy; the same text is in the game (EXTRAS, ABOUT, PRIVACY POLICY) |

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
- Privacy policy: fill in publisher name, contact email and date; host it at a public HTTPS URL; paste the URL into both consoles and into `AboutScreen.PRIVACY_URL`.
- Target API level: Play raises the required level every year. Before the first upload, read the level Play Console asks for. If it is above 35, set
  `gradle_build/target_sdk` in the "Android AAB" preset and add the matching `platforms;android-NN` line to `godot/tools/setup_android_sdk.sh`, then run a signed build.
  This was not changed blind: no Android build can be run in the development sandbox.
- Screenshots: 2 to 8 phone screenshots per store. Play takes a side ratio of at most 2:1, so capture at 1920 x 1080 (not at the 844 x 390 test size). Apple needs 2868 x 1320 (6.9 inch) and iPad sizes if iPad stays supported.
- Trailer (optional on both stores), artist-made key art for the feature graphic.
- Rating questionnaire and the data safety form: submit them in the consoles from the two draft files here.
- Package size: the AAB base module is over Play's 200 MB limit until the asset pack split of `docs/RELEASE.md` section 11 is built.
- A closed test on real phones, including a check that the haptics are felt.
- iOS: the team id in the preset is a placeholder; CI writes the real one from a secret.
