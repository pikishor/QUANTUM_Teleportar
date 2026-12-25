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
