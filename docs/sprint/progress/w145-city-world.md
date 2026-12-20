# w145-city-world progress (CITY AND WORLD, score_w144 gap 1)

Resumed after a usage limit: the partial work of branch `worktree-wf_3716f4f9-f2f-1` (3 WIP commits) was merged first and continued, not redone.
Nothing of the city, the map or the game was shrunk or removed: every change only adds, each behind an `*_OLD=1` switch for before / after.

## What is in
| Item | Where | Proof |
|---|---|---|
| THE SKYWAY set-piece: up to 10 glass-and-steel sky bridges over the core streets, 14-26 m up, 18-34 m spans, lit corridor, neon strip, SKYWAY sign, solid roofs | `scripts/world/city_skyway.gd`, hooked in `city.gd` / `street_detail.gd` | `tests/test_w145_skyway.gd` PASS (12 checks); `W145S_OLD=1` FAIL 9 of 12. Frames `cmp_skyway_noon/dusk/cross.jpg`, `cmp_street_noon.jpg` (bridge in the plain walk view) |
| Skyway cost: NO node and NO draw call (rides in the street-detail window mesh) with a 4-level LOD (full 70 m / body 200 m / 24-tri silhouette 620 m / none) | same | S3 of the skyway test; perf table below |
| Paid for by a coarser skinned shadow LOD (shadow pass of the hero / foes asks LOD bias 0.04, not 0.25) | `scripts/common/shadow_proxy.gd` (`W145L_OLD=1`) | MED total triangles 274.5k (was 278k in score_w144 notes, budget 280k) |
| Street mood: by a clear day the sun is the key and the sky the fill (ambient x0.85, sun x1.12), more height haze and grade on MED+; off at night, <=30 % under overcast | `scripts/world/world_mood_w145.gd`, `day_night.gd` | `tests/test_w145_street_mood.gd` PASS 6/6; `W145M_OLD=1` FAIL 3 of 6. (Fixed this run: the test now sets the clear sky itself, the headless world starts in rain.) |
| Lighter combat HUD: the MORE tray folds itself 0.35 s after a CAST button (ULT, C4, THROW, GADGET) is let go, and after 8 s untouched; one tap on MORE brings every button back | `scripts/ui/touch_controls.gd` (`W145H_OLD=1`) | `tests/test_w145_hud_declutter.gd` (real InputEventScreenTouch) PASS 16/16; `W145H_OLD=1` FAIL 3: the old ULT frame showed **19 discs**, now **12** (the base set). Frames `cmp_hud_ult_blast.jpg`, `hud_after_*.jpg`, `hud_tray_open.jpg` |

## Perf gate (PERF_CHECK=1 tools/perf_report.sh 0 1 2, staged view, 1280x720)
| Tier | draws | total draws | total triangles | verdict |
|---|---|---|---|---|
| LOW (w144 city, all W145*_OLD=1) | 82 | 98 | 148.0k | OK |
| LOW (w145) | 82 | 98 (+0) | 150.2k | OK |
| MED (w145) | 99 | 125 | 274.5k / 280k | OK |
| HIGH (w145) | 113 | 143 | 377.7k | OK |
The skyway adds 0 draw calls (LOW 98 = 98 with all W145*_OLD=1). Air views: see the tail of this log.

## Frames (844x390, HUD off unless named hud_*)
`docs/sprint/progress/w145-city-world/`: `before_low_*` / `after_low_*` per view, `cmp_*` = before (top) / after (bottom). Tool: `godot/tools/w145_city_world.sh TAG QUALITY OUTDIR`.

## Not done (honest)
- CC0 PBR: the city already carries scanned Poly Haven CC0 sets (`surface_textures.gd`: roads, sidewalks, brick, wall, metal, interiors; LOW gets one albedo tap). No new texture set was added this wave.
- Denser street props / building variety: no new prop kind this wave beyond the skyway.
- The mood change on LOW is small in frames (LOW has no shadow map); the bigger read is the skyway.

## Air views (tools/air_perf.sh, the PERF_CHECK air half), w145 build
| Tier | tank9 worst | flight worst | verdict |
|---|---|---|---|
| LOW | 96 draws, 117.3k tris (100+6 / 160k) | 88 draws, 148.7k | PASS |
| MED | 118 draws, 146.9k (140+6 / 280k) | 98 draws, 173.4k | PASS |
| HIGH | 119 draws, 173.0k (160+6 / 430k) | 118 draws, 220.3k | PASS |

MED frames added: `cmp_med_skyway_cross.jpg`, `cmp_med_skyway_noon.jpg`, `cmp_med_skyway_dusk.jpg`, `cmp_med_street_noon.jpg`, `cmp_med_avenue_noon.jpg` (before top, after bottom).

## Checker (wave 145, city-world)
Reviewed the diff against origin/main (code: `city_skyway.gd`, `city.gd`, `street_detail.gd`, `world_mood_w145.gd`, `day_night.gd`, `shadow_proxy.gd`, `touch_controls.gd`; nothing removed, no limit raised, no old test edited). Every run under `flock /tmp/w137_godot.lock`.

| Check | Result |
|---|---|
| `tests/test_w145_skyway.gd` | PASS 12/12; `W145S_OLD=1` FAIL 9 of 12 |
| `tests/test_w145_street_mood.gd` | PASS 6/6; `W145M_OLD=1` FAIL 3 of 6 |
| `tests/test_w145_hud_declutter.gd` as the builder left it | **FAIL 1 of 16** (H5, the idle fold). Cause: after two ULT casts the squads shot the hero dead during the 9 s wait (`Game.state = dead`), the HUD hides and the tray clock stops. A fault of the test, not of the tray. |
| the same test, fixed (commit 01d5219a) | `TestMode.god` for the run (as `w144_play_lib.gd` does) and one more check ("the hero is still in play"): PASS 17/17; `W145H_OLD=1` FAIL 3 of 17 (H3 twice, H5) |
| Older touch / HUD / city tests on the new code | all PASS: test_touch_audit, test_hud_declutter, test_w137_touch_play, test_w137_touch_layout, test_companion, test_garage, test_combat_w137_b, test_controls_w118, test_armour_w118, test_art_library, test_perf_budget, test_city_variety, test_world |
| `PERF_CHECK=1 tools/perf_report.sh 0 1 2` (rerun) | exit 0. LOW 82 / 98 total draws, 150.2k; MED 99 / 125, 274.5k of 280k; HIGH 113 / 143, 377.7k; air views PASS on all three tiers. Same numbers as the builder's. |

Corrections to the builder's notes:
- The "16/16" of the HUD test did not hold on a rerun (see above); it is 17/17 now.
- LOW total draws are 98 of 100, not the 95 the task quotes. The builder's old-city figure (also 98) was not re-measured by the checker.
- The coarser skinned shadow level (`shadow_proxy.gd`, bias 0.04) has no test of its own and no frame that shows the hero's shadow: a MED `run_a` pair with only that switch flipped has the hero in building shade in both. Its effect is proven only by the MED triangle count. Open item: a sunlit MED frame of the hero's shadow, old against new.
- Not run: the whole test suite (the shared machine was held by other runs for most of the session); only the tests listed above.
