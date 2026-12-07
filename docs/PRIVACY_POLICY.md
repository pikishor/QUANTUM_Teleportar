# Privacy Policy

**Quantum Teleportar** ("the game"), version 1.0 of this policy.

The same text is inside the game: title screen, EXTRAS, ABOUT, page PRIVACY POLICY (English, Spanish, Hindi).

## Publisher details
Publisher: [PUBLISHER NAME]
Contact for privacy questions: [CONTACT EMAIL]
Effective date: [DATE OF FIRST RELEASE]

## 1. What we collect
Nothing. The game does not collect, send, share or sell any personal information. It has no accounts, no adverts, no analytics, no crash reporting and no online features.

## 2. What stays on your device
Your progress, settings and graphics options are saved in files on your own device. The game never sends them anywhere, and uninstalling the game removes them.

On Android the game's files are left out of cloud backup. On iPhone and iPad they can be part of your own device backup (iCloud or a computer), which only you control.

## 3. Permissions
The game uses one permission: vibration, for the haptic feedback. It shows no prompt and gives access to no data. You can turn the feedback off in the game: OPTIONS, CONTROLS, VIBRATION.

The game asks for no access to your location, contacts, camera, microphone, photos or storage, and it does not use the internet.

## 4. Third parties
The game contains no third-party advertising, analytics or tracking software. The app store you got the game from (Google Play or the Apple App Store) may collect information about your download and your use of the store under its own privacy policy, which we do not control.

## 5. Children
The game is not directed at children under 13. Because it collects no personal information, it holds no data from anyone of any age.

## 6. Your rights
We hold no personal data about you, so there is nothing to access, correct or delete. Questions can be sent to the contact address above, which is also on the game's store page.

## 7. Changes
If a future version collects any data, this policy and the page in the game are updated before that version is released, and the new policy says what is collected and why.

---

## Notes for the owner (not part of the policy; do not publish this section)
The policy text above is complete and matches what the shipped build does. Three things only the owner can do:
- Fill in the three fields under "Publisher details". They are the only brackets in the file; `godot/tools/release/check_release_ready.sh` warns while one is left.
- Turn on GitHub Pages for the `/docs` folder of the `main` branch (repository Settings, Pages). The policy is then public at https://pikishor.github.io/QUANTUM_Teleportar/privacy/, built into `docs/privacy/index.html` by `godot/tools/release/make_privacy_page.py` (run it again after any change to this file; a test fails when the page and this file differ). Paste the URL into Play Console and App Store Connect. The game already opens it: ABOUT, button PRIVACY POLICY (`AboutScreen.PRIVACY_URL`).
- A lawyer's review is advised for the regions you sell in (GDPR, UK GDPR, CCPA/CPRA, children's rules). This file is not legal advice.

Every statement is held to the build by a test (`godot/tests/test_w138_store.gd`): the presets ask for VIBRATE and no other permission, INTERNET is off, Android backup is off, and the page in the game carries the same sentences. Re-check the policy before any release that adds analytics, crash reporting, ads, accounts, online play or purchases.
