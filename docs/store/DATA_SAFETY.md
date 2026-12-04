# Data safety (Google Play) and App Privacy (Apple): the answers for this build

These answers are true for the build as configured in `godot/export_presets.cfg`. `godot/tests/test_w138_store.gd` fails if a preset turns on INTERNET or any permission
other than VIBRATE, or turns Android backup on, so the form and the build cannot drift apart unnoticed. Re-answer both forms before any release that adds an SDK.

## Google Play: Data safety form
| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | No |
| Is all of the user data collected by your app encrypted in transit? | Not asked (no data collected) |
| Do you provide a way for users to request that their data is deleted? | Not asked (no data collected) |
| Data types collected | None |
| Data types shared | None |

Other Play declarations:
| Declaration | Answer |
|---|---|
| Ads | No, the app does not contain ads |
| App access | All functionality is available without special access (no login) |
| Target audience and content | 18 and over (or 16 and over); not designed for children |
| News app, COVID-19 app, health app, financial features, government app | No |
| Advertising ID | Not used (the manifest has no AD_ID permission) |
| Permissions declared | `android.permission.VIBRATE` only (normal permission, no prompt) |

## Apple: App Privacy
| Question | Answer |
|---|---|
| Do you or your third-party partners collect data from this app? | No: "Data Not Collected" |
| Tracking (App Tracking Transparency) | None; no prompt is shown |
| Privacy manifest | The Xcode project Godot generates includes `PrivacyInfo.xcprivacy`; review the `privacy/*_access_reason` lines of the iOS preset against Apple's list before the first upload |
| Export compliance | The game uses no non-exempt encryption: answer "No" |

## What to change when the game changes
- Crash reporting, analytics, ads, accounts, cloud saves or purchases: both forms, `docs/PRIVACY_POLICY.md`, the PRIVACY POLICY page in ABOUT (`godot/scripts/ui/about_screen.gd`) and this file, all before the release.
- A new Android permission: `tools/release/check_release_ready.sh` and the test above must be told why it is needed.
