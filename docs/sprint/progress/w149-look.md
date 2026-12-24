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
| Street furniture | `scripts/world/street_shapes_w149.gd`, `street_detail.gd`, `city_kit*.gd`, `city_district_rows.gd`, `mesh_builder.gd` | third detail level within 16 m: leafy tree crowns, curved scalloped parasols, bistro chairs, round tables with cups, sagging awnings; bevelled edges on the near kit |
| Hero | `hero_body.gdshader`, `hero_suit.gd`, `hero_weight.gd`, `hero_clips.gd` | three clear tones (dark cloth, clean plates, paint), boots with sole and welt that bend at the toe joint (the "claw" was a rigid boot over bending toes), chest up at a walk, upright ready stance, shoulders turn on a stop / start and tilt into a turn |
| People | `prop_crowd_core.gdshaderinc` | standing and seated people look round, nod, lean, and talk with their hands on top of their clips; umbrellas are domes |

Test: `tests/test_w149_look.gd` (old code fails: see results below).
