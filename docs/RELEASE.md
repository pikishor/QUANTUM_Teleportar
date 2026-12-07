# Release guide (Android Google Play + iOS App Store/TestFlight)

For the owner. Everything here is done by you in a store console or a terminal; the repository only holds workflows. **Never paste keystores, passwords, API keys or certificates into chat, issues, commits or files. They go only into GitHub encrypted secrets.** Nothing below is triggered automatically except by a `v*` tag or a manual workflow run.

Quick self-check any time: `godot/tools/release/check_release_ready.sh` (add `--built godot/build/android` after a build).
Related: `docs/DEPLOY.md` (secret reference), `docs/PRIVACY_POLICY.md`, `docs/store/` (listing text, data safety and rating answers, store art).

Identity used everywhere: package/bundle id `com.quantumteleportar.app` (cannot change after first publish; edit `godot/export_presets.cfg` before the first upload if you want another), name "Quantum Teleportar".

## 1. Accounts (one-time)
1. **Google Play Console**: https://play.google.com/console, one-time registration fee. Personal accounts created after Nov 2023 must run a closed test (12+ testers, 14 days) before requesting production access; plan for it.
2. **Apple Developer Program**: https://developer.apple.com/programs/ (annual fee). Create the app record in App Store Connect with the bundle id above.
3. Decide the publisher name and a support email; both show publicly.

## 2. Android signing (create the keystore locally)
Run on your own machine, in a folder outside the repository:
```bash
keytool -genkeypair -v -storetype PKCS12 -keystore upload.keystore -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
```
- When asked, use **the same password for keystore and key** (Godot accepts one password).
- **Back up `upload.keystore` and the password in a password manager plus an offline copy.** Never commit it.
- Use Play App Signing (default for new apps): this key is only the *upload* key; Google holds the real signing key, so a lost upload key can be reset via Play support.

Add the four secrets (web UI: repo *Settings, Secrets and variables, Actions, New repository secret*), or with the `gh` CLI (it prompts, so nothing lands in shell history):
```bash
base64 -w0 upload.keystore | gh secret set ANDROID_KEYSTORE_BASE64      # macOS: base64 -i upload.keystore
gh secret set ANDROID_KEYSTORE_PASSWORD     # paste when prompted
gh secret set ANDROID_KEY_ALIAS             # the alias, "upload" above
gh secret set ANDROID_KEY_PASSWORD          # same value as the keystore password
```
Optional, for automatic upload to the Play internal track: create a service account in Google Cloud, grant it access in Play Console (*Users and permissions*), and store its JSON as `PLAY_SERVICE_ACCOUNT_JSON`.

## 3. Versioning
One scheme, in `godot/tools/release/version.sh` (w138):
- The source of truth is `config/version` in `godot/project.godot` (now `1.0.0`). ABOUT in the game shows it, and all three export presets carry the same number; `version.sh check` and `tests/test_w138_store.gd` fail when they differ.
- `versionName` (what users see): a tag `v1.0.1` gives `1.0.1`. A build that is not a tag takes the committed version plus a suffix: `1.0.0-dev.<run>` (debug APK), `1.0.0-rc.<run>` (signed manual run). iOS takes the three numbers without a suffix.
- `versionCode` (integer, must rise on every Play upload) is `10000 + github.run_number`; nothing to edit. The committed presets carry `10000`, so a build made on a desk is older than every CI build. The iOS build number is the same integer.
- The export scripts write the CI's name and code into the workspace copy of the presets and of `project.godot`, so ABOUT shows what the store shows.
- To start a new version: `godot/tools/release/version.sh apply 1.1.0`, commit, tag `v1.1.0`.
- Release: `git tag v1.0.0 && git push origin v1.0.0` (or Actions, Android, Run workflow, tick *release*).

## 4. Building
- **Android** (`.github/workflows/android.yml`): the `android` job always builds the debug APK. The `release` job runs on tags or when *release* is ticked; it **skips cleanly when the four secrets are missing**, otherwise produces a signed `.aab` (upload to Play) and a signed release `.apk` (sideload/testers). Artifacts are kept only in private repositories (public-repo artifacts are world-downloadable); the keystore password and alias reach only the two export steps (step-level `env:`), never `GITHUB_ENV`, and the decoded keystore is deleted at the end of the job; `tests/test_release_workflows.gd` lints all workflows and release scripts for this; in a public repo, do the release build locally: export the four `GODOT_ANDROID_KEYSTORE_RELEASE_*` variables (see `godot/tools/export_android.sh`) and run it.
- **iOS** (`.github/workflows/ios.yml`, manual or tag): always exports the Xcode project and a compile check. The Xcode project artifact (`ios-xcode-project`) is kept while no signing secrets exist or the repository is private: with the signing secrets set the team and bundle ids are written into the project, and artifacts of a public repository are downloadable by anyone. With signing secrets and *release* it archives a signed `.ipa`; with App Store Connect secrets and *testflight* it uploads to TestFlight. Secret names are in `docs/DEPLOY.md` (`IOS_CERT_P12_BASE64`, `IOS_CERT_PASSWORD`, `IOS_PROVISION_PROFILE_BASE64`, `IOS_TEAM_ID`, `IOS_BUNDLE_ID`, `APPSTORE_ISSUER_ID`, `APPSTORE_API_KEY_ID`, `APPSTORE_API_PRIVATE_KEY`).
  Apple setup: create an *Apple Distribution* certificate (export as .p12 with a password), an *App Store* provisioning profile for the bundle id, and an App Store Connect API key (Users and Access, Integrations). Encode files with `base64 -i file | gh secret set NAME`.
- Known untested: signed AAB/APK and the signed iOS/TestFlight path have never run (no secrets existed). Expect to fix small things on the first real run; do a manual run before relying on a tag.

## 5. First upload
- Play: Console, Create app, Production later; first do **Internal testing**: upload the `.aab` (or let CI), add yourself as tester, install from the Play link, play 10 minutes.
- Apple: TestFlight build appears after processing; answer the export-compliance question (the game uses no non-exempt encryption: "No", or set `ITSAppUsesNonExemptEncryption` false).
- Check the size on the check script; Play limits the AAB's base module to 200 MB and each asset pack to 1.5 GB; `export_android.sh aab` splits the game into asset packs and checks both (section 11).

## 6. Store listing checklist
- [ ] App name (30 chars max on Play), short description (80), full description (4000), keywords (Apple, 100)
- [ ] Category: Games, Action
- [ ] Privacy policy URL: https://pikishor.github.io/QUANTUM_Teleportar/privacy/ (the page `docs/privacy/index.html`; turn on GitHub Pages for the `/docs` folder of `main`, and fill in the publisher details first, then run `godot/tools/release/make_privacy_page.py`)
- [ ] Text: `docs/store/LISTING.md`. Forms: `docs/store/DATA_SAFETY.md`, `docs/store/CONTENT_RATING.md`. Art: `docs/store/art/`
- [ ] Support email, optional website
- [ ] Contact details, target audience (adults, not children), "does not contain ads" = yes
- [ ] Screenshots, icon, feature graphic, optional trailer (sizes below)
- [ ] Release notes, countries, price (Free or paid; no in-app purchases are wired up)
- [ ] Content rating questionnaire, data safety / privacy label, app access (no login needed)

## 7. Content rating answers (be honest; answer for the build you ship)
The game is a sci-fi third-person shooter against alien insectoid and robotic enemies, with a mature tone (docs/HANDOFF.md targets 17+/Mature).
- **Violence**: yes. Frequent shooting of alien creatures and bio-mechanical drones; some human characters exist in the story. Gore/blood effects are **off by default** (`Game.graphic_violence=false`); if the shipped build has no setting that turns them on, answer "no realistic blood/gore". If it can be enabled, say "mild/optional blood" and rate for that.
- Violence against human-like characters: answer per what the shipped build allows (enemies are aliens; if the player can shoot human NPCs, say yes).
- Sexual content/nudity: none. Profanity: answer per the radio/story lines (review `scripts/story/story_data.gd`). Drugs/alcohol/tobacco: none unless the story text mentions them. Gambling: none. User-generated content, chat, location sharing: none. Digital purchases: none.
- Expected outcomes: IARC roughly ESRB Teen/Mature 17+ and PEGI 16, Apple 12+/17+ depending on answers (Apple's questionnaire has "frequent or intense realistic violence" and "cartoon or fantasy violence" levels: choose "frequent/intense" cartoon-or-fantasy for this game and "none" for realistic if true). Do not under-answer; stores check and can pull the app.

## 8. Data safety (Google) and App Privacy (Apple)
The game collects no data and has no third-party SDKs that do (confirm before each release):
- Google Data safety: "No data collected", "No data shared", data not encrypted-in-transit question is not applicable (no network). Delete-data URL not needed.
- Apple App Privacy: "Data Not Collected". The generated Xcode project includes `PrivacyInfo.xcprivacy` (required-reason APIs); leave it, and review it if you add SDKs.
- If you later add crash reporting, analytics, ads or purchases, update both forms **and** the privacy policy before shipping.

## 9. Store asset sizes
Google Play: app icon 512x512 PNG (32-bit, <1 MB); feature graphic 1024x500 JPG/PNG; phone screenshots 2-8, 16:9 or 9:16, each side 320-3840 px (landscape 1920x1080 is fine); 7-inch/10-inch tablet screenshots optional (recommended for tablet visibility); optional YouTube trailer.
Apple App Store: icon 1024x1024 PNG, no transparency, no rounded corners; screenshots required at 6.9-inch iPhone (1320x2868 portrait or 2868x1320 landscape) and 13-inch iPad (2064x2752 / 2752x2064) when iPad is supported; 6.5-inch accepted as fallback (1284x2778 / 2778x1284); 1 to 10 each; optional app preview video 15-30 s.
(Sizes change; confirm in the consoles.) The project icon is `godot/assets/icon/icon_1024.png` (opaque 1024x1024, also the iOS icon) with Android adaptive layers `icon_fg_432.png`, `icon_bg_432.png`, `icon_mono_432.png` (themed icon) and `icon_192.png`; all are generated by `godot/tools/release/make_icon.py` (quantum theme: bright core, two orbit rings, teleport spark) and wired in `export_presets.cfg` and `project.godot`. Replace them with artist-made art when available (keep the file names).

Screenshots at these sizes: `godot/tools/release/store_shots.sh` (sets `play_phone` 1920x1080, `play_tablet` 2560x1440, `apple_6_9` 2868x1320, `apple_6_5` 2778x1284, `apple_ipad_13` 2752x2064; 8 spots each, PNG, RGB, into `docs/store/screenshots/<set>/`). It renders the game itself at the store size; nothing is scaled.

## 10. Before production
- [ ] Real-device test on a low/mid Android and an iPhone (perf gate `godot/tools/perf_report.sh` is only a desktop proxy)
- [ ] Privacy policy reviewed and live; forms match
- [ ] `check_release_ready.sh` shows no FAIL
- [ ] Play: closed testing requirement met if applicable; staged rollout (start 10-20%)
- [ ] Back up the keystore and all secrets elsewhere

## 11. Package size and Play Asset Delivery (J3/J4)
Measure: `godot/tools/import.sh`, then `python3 -I godot/tools/release/size_plan.py` (phone-format content per class from the current import) and, for a built pack, `python3 -I godot/tools/pck_list.py game.pck`.
Done (in the repository; no visible change at MED/HIGH except ORM and emission masks at 1K):
- `assets/generated/*` (36 MB, unreferenced at runtime, gitignored build intermediates) is excluded in all three presets.
- ORM and emission masks import at 1K (`tools/release/tune_imports.py`, idempotent); ORM uses ETC2 instead of ASTC. Albedo and normal atlases stay 2K ASTC (`test_perf_budget` asserts it); LOW already halves them at run time.
- Long ambience, babble, steps, impacts, sirens and similar sounds import at 22.05 kHz (about 5 MB saved); shots, UI and stings keep full rate; music is already Ogg.
- Estimated phone content is now about 320 MB (about 415 MB before), plus the engine template (60-90 MB). The content's weight is the 2K surface sets (85 MB), 2K model normals (84 MB) and 2K albedo (42 MB).
Per-tier textures (wave 60): the 1K ORM / emission imports above stay the default for every asset (LOW and MED never load anything bigger). HIGH alone loads 2K twins (`*_2k.jpg|png`, `process/size_limit=2048`, separate imports) for the hero (`player_orm`, `player_emit`) and the starter car (`car_sedan_orm`, `car_sedan_paint_orm`): `TextureBudget.upgrade_high()`, called from `main.gd` before models are instantiated, swaps them into the shared materials (`--high-textures` forces it for bots; `PERF_HIGHTEX=1 tools/perf_report.sh` measures it). Measured texture memory (perf gate, sandbox): LOW 166, MED 216, HIGH 307 -> 329 MB (limits 200 / 260 / 360). Doing the other two large cars as well gave HIGH 360 (no margin), so they were left at 1K. APK growth: 4 twin sources 2.2 MB in the repo, about 13.4 MB of compressed `.ctex` in the package (one GPU format per build). Draws and triangles are unchanged.

### Play Asset Delivery (wave 140): the base module holds the engine only
What Play limits is not the bundle but its parts: the **base module 200 MB**, **each asset pack 1.5 GB**, all install-time packs together 4 GB. So a 2 GB game ships as a small base module and several asset packs. Nothing is compressed, scaled down or left out to get there, and the plan is to keep it that way: more content means more packs, not smaller assets.

How it is built (`godot/tools/export_android.sh aab` does all three steps):
1. `python3 -I godot/tools/release/asset_packs.py install android/build` patches the engine's Gradle template. Godot 4.6 already writes the whole exported project into one install-time pack (`assetPackInstallTime`) when the format is AAB, so no game file is in the base module (the statement above that the base was over 200 MB counted the game's content against it; that was wrong). One pack stops at 1.5 GB, so the tool adds more.
2. The export. When Gradle starts it runs `asset_packs.py split`, which sorts the exported files by the rules of `godot/tools/release/asset_packs.json`: `qtTextures` (`assets/textures`, `icons`, `ui`), `qtModels` (`assets/models`, `anim`), `qtAudio` (`assets/audio`), `qtWorld` (`assets/world`, `world_data`, for baked world data when it exists). An imported file follows the path of its source. A pack that reaches 1.4 GB opens the next one by itself (`qtTextures2` ...). Scripts, scenes and the `.import` maps stay in the engine's pack.
3. `asset_packs.py check build/android/quantum-teleportar.aab` reads the built bundle and fails the build when the base module is over 200 MB, a pack is over 1.5 GB, the install-time packs are over 4 GB together, or the game's files sit in the base module. `check_release_ready.sh --built` runs the same check in CI.

Why install-time only: install-time packs arrive with the app and Android serves their files through the same asset manager as the base module, so `res://` paths work with no code in the game, no download screen and no INTERNET permission (the privacy policy says the game does not use the internet). Fast-follow and on-demand packs must be fetched and located with the Play Core library; the game does not carry it, so `asset_packs.py` refuses those delivery types instead of building a bundle whose files cannot be found. Above 4 GB of install-time content, the next step is a Play Core plugin plus a fast-follow pack, and then the policy and the data safety form must be re-read (network use).

Measure without a build: `python3 -I godot/tools/release/asset_packs.py plan` (after `godot/tools/import.sh`) prints each pack's size from the current import.

Not verified here: no Android SDK or export template is in the development sandbox, so no bundle was built. Checked instead: the Gradle snippet runs in Gradle 8 on a stand-in project, the file sorting and the bundle check run in `godot/tests/test_w140_store.gd`. Before the first production upload, build the AAB in CI (the Android workflow with "release" ticked), read the `asset packs:` lines and the check in the log, upload to the internal testing track and start the game from Play on a phone: textures, models and sound present means the packs are read. The debug and release APKs are not split and may be any size (Play does not take them; they are for sideloading and testers).
