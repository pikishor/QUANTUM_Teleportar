# w149-look: visuals, animation, world look

Branch `w149-look` from 7c939821. Old look for every item: `W149_OLD=1`. Frames 844x390, software Vulkan, under `w149-look/`.

## Why noon was grey (found in the code)
1. `fog_height` 8 m with height density: a camera at 1.8 m stands inside it, so every pixel, the hero's own boots included, got about a quarter of flat haze at zero distance.
2. Facades, ground, props, people and hero carry night paint (albedo 0.05 to 0.1) plus a constant blue "neon bounce" emission.
3. Glass and car paint mirrored a constant night sky.

## What changed
| Part | Files | What |
|---|---|---|
| Daylight | `scripts/world/daylight_w149.gd`, `assets/shaders/daylight.gdshaderinc`, building / ground / prop / crowd shaders | haze top 8 to 0.6 m and thinner distance haze by day; whiter and stronger noon sun; global `day_look` (0 at night) turns the night lifts off and the day paint on; sky, clouds and skyline stand in windows |
| Shops | `building_core.gdshaderinc`, `shop_room()` | interior-mapped rooms: floor, lit ceiling, side walls, shelves of goods, counter with a keeper, window display (mannequins, goods, screens, bar stools and guests). No draw, no triangle, all tiers |
| Close cars | `prop_nearcar_common.gdshaderinc` | deeper paint, mirror coat bent over the panels, sun glint, sky in the glass; all tiers |
| Street furniture | `scripts/world/street_shapes_w149.gd`, `street_detail.gd`, `city_kit*.gd`, `city_district_rows.gd`, `mesh_builder.gd` | round shapes per prop within 20 m of the camera (first cut: per 40 m cell, which carried them 56 m away and put MED over its budget): leafy tree crowns, curved scalloped parasols, bistro chairs, round tables with cups, sagging awnings; bevelled edges, slatted crates, wheelie bins with bowed lids, market stalls with fruit, round drums |
| Hero | `hero_body.gdshader`, `hero_suit.gd`, `hero_weight.gd`, `hero_clips.gd` | three clear tones (dark cloth, clean plates, paint), boots with sole and welt that bend at the toe joint (the "claw" was a rigid boot over bending toes), the boot shaft follows the shin (it stood off the calf like a flap), chest up at a walk, he stands tall instead of in the captured combat crouch (`HeroClips._stand`), shoulders turn on a stop / start and tilt into a turn |
| People | `prop_crowd_core.gdshaderinc` | standing and seated people look round, nod, lean, and talk with their hands on top of their clips; umbrellas are domes |
| Budget | `city_stream.gd`, `city.gd` | roof clutter that its own building hides from the street is left out of the windows (`roof_blind`), 89 pieces / 3,476 triangles at the MED spawn |
| Films | `tests/bot_w147_film.gd`, `bot_w148_film.gd` | they hid every CanvasLayer, the picture grade (`atmosphere_post`) too, so films were brighter than the game: the grade stays now; `W148_WEATHER=clear` |

Tests: `tests/test_w149_look.gd`, `tests/test_w149_roofs.gd` (`W149R_OLD=1`).

Note for the integrator: `test_world` checks that EVERY instance within a family's fade distance is in the window. That stays true for `City.update_streaming(xz)`, which gives no eye height; the
live camera (height known) leaves out hidden roof clutter. `test_w149_roofs` checks that case with lines of sight from all over the window's reach. `test_world` itself is unchanged.

## Traps found on the way
- **Stale shader cache in the software renderer.** For hours my films showed the hero as a dark blue figure without his key light; a clean `shader_cache` showed him lit. Before / after frames of
  the hero must be taken with a fresh `XDG_DATA_HOME`. With the right picture the fault was the opposite: his camera-side key burnt his face out at noon (`HERO_KEY_DAY`).
- **Haze is also a culling distance.** `TerrainWorld.update_visibility` draws terrain as far as the fog lets you see: thinner noon air drew it 2.4 times as far (LOW airfield `foot_base` 118k to 170k
  triangles, over 160k). `DaylightW149.thin` keeps the two apart. The city gate runs in rain and did not show it; the airfield gate did.
- `HeroClips` dropped the captured pose in ONE frame at a first step to the side; from the taller stance the hips fell 4.5 cm (`test_w146_gait_glide` G4). Faded now.

## Tests
- New: `test_w149_look` 29 checks, about 27 s (old look: 23 fail); `test_w149_roofs` 3 checks, 14 s (cull off: 2 fail).
- `test_w128_open` "drives the tank into the street lamp and on past it" is a coin flip: blocked by a street tree's trunk (0.16 m, it slips between the test's rays, 1.2 m apart). It failed and
  passed with BOTH looks (`W149_OLD=1`: 1 of 2 failed). Not changed; the test now prints what blocks the tank. A tank stopped by a street tree is an open point of the game.

## Budget (perf_report, software Vulkan, mobile renderer)
| | Limit | Start of this session | Now |
|---|---|---|---|
| LOW total / death | 100 draws, 160,000 tris | not measured | 97, 153,930 / 105, 158,638 (other runs: total up to 156,490) |
| MED total / death | 140 draws, 280,000 tris | 125, 281,981 (OVER) | 125, 271,471 / 136, 265,079 |
| HIGH total / death | gate verdict OK | not measured | 143, 382,483 / 153, 383,816 |
| Airfield LOW / MED / HIGH | | LOW foot_base 169,928 (OVER) | all pass |

MED: 10,510 triangles freed against the first cut; Wave 148 was 275,979, so MED ends about 4,500 below it. LOW has only about 1,400 triangles of room left in the death view and 3,500 to 6,000 in the total: the branches merged after this one should look at it.

## Frames
`w149-look/`: left Wave 148, right now. `low_hero_traffic_noon`, `med_hero_traffic_noon`, `med_city`, `high_city` (taken before the last hero and haze fixes, no hero in them); `high_hero_now_front_back` shows only the new look.

## Not fixed
- The seated listener still moves little; background people close to the camera are simple shapes.
- Dusk and night are almost unchanged on purpose. Rain (the game starts in it) keeps part of its haze, so the first minutes gain less than a clear noon.
- LOW hero has no cast shadow (as before). Bollards, street boxes and far trees are still plain.
- Not run on a real phone: all frames are the software renderer.

## Checker

Reviewed against 7c939821, frames looked at side by side, software Vulkan, 844x390.

**The first ten minutes (not in the report above).** A new game starts at 21:00 in rain (`DayNight.START_HOUR`, `CYCLE` 720 s = 30 s a game hour). `day_look` is 0 until about 05:00 (minute 4) and full at about
07:30 (minute 5.3), and the weather then walks on from rain, so a clear noon is not something a new player is sure to see. At the start, Wave 148 and this branch look nearly alike
(`checker_low_start_night_w148_vs_now.jpg`): the narrower stance, the shop rooms and the near chairs differ; the hero's surface, the road, the sky and the cars do not read as different. **Open.**

**Fixed here.**
- Hero's face at a clear noon was a burnt, saturated orange with black shadows, worse than Wave 148. The skin now keeps 0.72 of its saturation, gets a bluish fill of 0.42 and no back light by day.
- The road at a clear noon was near-white sand (about 200 of 255) and the crosswalk paint about the same: the markings were gone. The asphalt now keeps half its night albedo by day; paint and pavement as before.
- White and silver vans and cars showed a brick pattern in the sun (the window rows of the reflected skyline aliasing on a curved coat). `day_reflection` takes `floors`; 0 on cars and on the hero.
- Main's Wave 148 CI round 3 merged.
- `test_w149_look` #8: the two controls (`asphalt_day`, `skin_day_fill` / `skin_day_sat`) exist and hold; both fail on 7e959dd7. These are checks of the shader controls, not of pixels: the frames are the proof.
  The brick pattern has no test.

**Tried and dropped.** A stronger night flank shading and mirror on the close cars: the two frames looked the same, so it is not in.

**Confirmed.** `test_w149_look` on the old look (`W149_OLD=1`): 23 of 29 fail. `test_w149_roofs` with `W149R_OLD=1`: 2 of 3 fail. No file deleted since 7c939821.

**Frames.** `checker_low_noon_w148_vs_now.jpg` (left Wave 148, right with the face and road fixes, before the van fix). The other frames of this folder predate these fixes.

**After the last fix and the merge of main.** Pass: `test_w149_look` (31 of 31), `test_w149_roofs`, `test_materials_v2`, `test_quantum_materials`, `test_wear_layers`, `test_w143_visuals`,
`test_w148_district_rows`, `test_w148_rows_spread`, `test_streets_interiors_options`, `test_director_round3_b`, `test_critic_look_w113`.
LOW staged perf: total 97 draws, 153,930 triangles; death view 105 draws, 151,376; verdict OK. MED, HIGH and the airfield views were NOT rerun by the checker (the checker's changes are shader code and one test; main's
change makes the district row meshes lazily). `checker_low_traffic_noon_final.jpg` is the final code; no van passed in that take, so the van fix is not shown by a LOW frame.
