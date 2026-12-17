# w143-visuals-world: building shadows and street canyons on every tier

Evidence read first: `docs/sprint/score_w142.md`. It scores Visuals 4 and World 5, and says "the city still reads as the same flat toy-box".

## Why the city read as a toy box

These frames are in `w143-visuals-world/before_low_*`: the wave 142 code at 844x390, HUD off.

LOW has no shadow map at all (`PostFx2.SHADOW[0].on = false`). MED's shadow map ends at 55 m. So:
- every street, facade, car and bench stood in full sun at every hour;
- no tower shaded the street beside it;
- the lower floors of a narrow street were as bright as the roofs.

The lighting was the sky's ambient everywhere. That flat, even light is what makes a scene read as a toy model.

## What changed (no draw call, no triangle, about 1.2 MB of texture)

| Item | Where | What it does |
|---|---|---|
| Height map of every roof | `scripts/world/city_sun_shadow.gd` (`CitySunShadow.build`), called from `city.gd _build_buildings` | Rasterises the top faces of each building class mesh, scaled to its lot, into a 1104 x 1104 R8 image (2 m per texel, height / 2 m), in the light map's rect. Setback tiers keep their own heights. |
| Sun march | `assets/shaders/city_sun_shadow.gdshaderinc` (`hs_occlusion`) | Takes 7 (LOW), 9 (MED) or 10 (HIGH) taps of the map from the pixel towards the sun. A roof above the ray shades the pixel. The penumbra widens with distance from the caster. |
| Warm key against cool shade | `hs_light` | A surface the sun reaches head-on gets a warm key: albedo x (1.24, 1.13, 0.97) times cos. A shaded one keeps a cool sky fill: x (0.34, 0.40, 0.54). Specular drops in the shade. |
| Street canyon | `hs_canyon` (facades), `hs_ground_ao` (street) | The lower floors of a facade that faces a building across a narrow street see less sky than its top floors. The street floor between tall blocks is dimmer than an open crossing. The foot of every wall gets a contact shade where it meets the pavement. This applies day and night: it darkens the albedo only, and emission (windows, neon) is untouched. |
| Who runs it | `ground_core.gdshaderinc` (lite and full ground), `building_core.gdshaderinc` (city facades, shop-cut copies), `prop_core.gdshaderinc` (street furniture and facade kit), `prop_nearcar*.gdshader` (traffic cars) | A bench or a car in a tower's shade is shaded like the street under it. |
| The sun | `day_night.gd apply()` calls `CitySunShadow.set_sun` | Writes the global `city_sun` (registered in `game.gd`): the direction towards the sun, and a strength that is full by day, 0 at night, and 0.15 x under overcast. |
| Tiers | `CitySunShadow.apply` from `city.gd set_quality` and `near_traffic.gd set_tier` | **LOW:** the march covers the whole view. **MED and HIGH:** the real shadow map keeps the near field, and the march fades in from 0.7 x to 1 x of the shadow distance (55 m on MED, 130 m on HIGH). **LOW+:** off. |

`W143V_OLD=1` gives the wave 142 look (no march, no canyon).

## Frames (proof)

`docs/sprint/progress/w143-visuals-world/`, 844x390, HUD off, weather held clear. The same fixed camera poses come from `tests/bot_w143_city_look.gd`, run by `tools/w143_city_look.sh TAG QUALITY OUTDIR`, so each pair shows the same picture:
- `before_*`: `W143V_OLD=1`
- `after_*`: this code
- on LOW (`_low_`) and MED (`_med_`)

| View | What to look at |
|---|---|
| `*_low_avenue_pm` | 16:00, the avenue. The near road now lies in the shade of the west blocks. The sunlit east facades are warm. Before, it was one even grey from kerb to kerb. |
| `*_low_street_pm`, `*_low_street_noon` | The sidewalk under the shop row is in shade. The sunlit road and sidewalk are warm. Before, both were the same flat grey. |
| `*_low_block_pm`, `*_med_block_pm` | From 22 m up: tower shadows fall as diagonal bands across the facades and the crossing. MED shows them beyond its 55 m shadow map. |
| `*_street_night` | Night is unchanged, apart from the canyon dimming of the lower floors. Neon and windows are emission and are not touched. |

## Tests

`tests/test_w143_visuals.gd`: the real main scene at 844x390. It passes 26 of 26 checks on this code. It fails 9 of 26 with `W143V_OLD=1`: every check marked `[old fails]`.

The checks:
- **#1:** 200 of 200 lot centres hold their roof in the map, and the crossings hold none.
- **#2:** LOW ground and facades march the map. MED has the march beyond 55 m. LOW+ is off.
- **#3:** `city_sun` is full at noon, 0 at night and weak when overcast.
- **#4:** at 16:30, the street behind each of 30 tall core towers is in its shade. The sun side is lit.
- **#5:** all 27 street-furniture materials and both traffic-car materials march the map.
- **#6:** 20 of 20 facades that face a building of their own height see less sky at street level than at the top.

The CPU copy of the march (`CitySunShadow.occlusion` / `canyon`) uses the same taps and soft edge as the shader. The test feeds it the material's own tap count and the global sun.

Existing tests run once after the change. All 16 PASS:
- test_w140_visuals
- test_day_night
- test_lighting_polish
- test_materials_v2
- test_quantum_materials
- test_visual_fixes2
- test_post_fx2
- test_world_look_w136
- test_traffic_density
- test_signage
- test_wear_layers
- test_world
- test_atmosphere
- test_city_kit
- test_big_city
- test_cars_v2

## Perf gate (`PERF_CHECK=1 tools/perf_report.sh 0 1 2`)

| Tier | Total draws | Total triangles | Texture MB | Verdict |
|---|---|---|---|---|
| LOW | 94 / 100 | 138 k / 160 k | 124 | OK |
| MED | 125 / 140 | 279.1 k / 280 k | 155 | OK |
| HIGH | 143 / 160 | 389 k / 430 k | 221 | OK |

- AIRFIELD views (`tools/air_perf.sh`): LOW PASS, MED PASS, HIGH PASS (exit 0).
- The HIGH AIRFIELD views ran on their own, because the combined run reached its 30-minute background limit.
- The change adds no node, mesh, instance or light, so draws and triangles cannot move. Texture memory grows by one 1.2 MB R8 map.
- GPU cost is fragment ALU plus a few taps of a tiny texture: 7 to 10 taps for the march, plus 2 (facade canyon) or 5 (ground canyon and wall foot). The perf gate does not measure GPU time on lavapipe. On a weak phone, LOW+ switches it all off.

## What is NOT done (honest)

- **New PBR texture sets (ambientcg / polyhaven):** not added this run. The city already carries scanned CC0 Poly Haven sets (`tools/materials/world_materials.json`). New sets cost texture memory and a download pipeline, and this run spent its time on the lighting, which was the larger toy-box cause.
- **More street props and more building variety:** not added. MED sits at 279.1 k of 280 k triangles and LOW at 94 of 100 draws, so there is no room for a new family without first freeing budget.
- **LOD / impostor work:** not done.
- **What the march leaves unshaded:** the hero and the player-driven vehicles are not shaded by it. Their shaders are separate and are not touched.

## Checker (wave 143)

Re-run by the checker, under the shared lock, to the end:

| Run | Result |
|---|---|
| `tools/test.sh tests/test_w143_visuals.gd` | PASS, 26 of 26 |
| `W143V_OLD=1 tools/test.sh tests/test_w143_visuals.gd` | FAIL, 9 of 26 (#2 x3, #3 x2, #4, #5 x2, #6) |

Not re-run by the checker: the 16 existing tests, the perf gate and the frame capture. Those figures are the builder's.

Review of the diff (no code change needed):
- Only additions. No file, test or content removed, no limit raised.
- Materials that never get `CitySunShadow.apply` keep `hs_steps = 0`, so every other user of the ground, building and prop shaders looks as before.
- The test proves the map, the settings and a CPU copy of the march. It does not read rendered pixels (the headless renderer draws nothing). The only proof that the shader itself matches is the frames.

Limits a scorer should know:
- The gain in the frames is modest. `avenue_pm` and `block_pm` show it; the street-level noon and night views look almost the same as before.
- On MED and HIGH, inside the real shadow map's range, a sun-facing surface gets the warm tint even where the real shadow map shades it. The march does not know about that shade there.
- The hero and player vehicles still ignore building shade.
- GPU cost of the extra texture lookups is not measured by the perf gate.
- MED triangles are 279.1k of 280k, 1.1k above the 278k in the brief. This change adds no geometry, and the base was not re-measured.
- Textures, props, building variety and LODs were not touched. Visuals and World will not reach 8/10 from this change alone.
