# w150-city: buildings outside, trains, ULTRA tier

## ULTRA tier (ready, other parts may use it)
- `Game.quality` stays 2, flag `Game.ultra`; ask `Ultra.on()` or `Ultra.pick(high_value, ultra_value)` (`scripts/common/ultra.gd`). `Game.tier_index()` is 4, label ULTRA.
- Switch: chip in OPTIONS > GRAPHICS, `Game.set_tier_index(4)`, `--quality=3`. Any `Game.set_quality(n)` leaves it.
- Budget: `PerfProbe.ULTRA_BUDGET` (300 draws, 1,200,000 triangles). `tools/perf_report.sh 3`.
- Never automatic. `AutoQuality` leaves it under 30 FPS for 4 s or with the battery at 46 C or more for 6 s.
- `quality_changed` also fires on HIGH <-> ULTRA.

## Buildings
| Part | File | What |
|---|---|---|
| 12 styles, mix per zone, colours, wall texture arrays | `scripts/world/arch_styles.gd`, `assets/shaders/arch.gdshaderinc` | one table for the painted wall, the relief and the models. `Building.arch` is the style; `Building.style` keeps the old class for walk-in kinds |
| Facade shader | `building_core.gdshaderinc` | ten scanned wall materials (albedo, normal, roughness), spandrels, trim, round window heads, sun shadow of the recess on the pane, roofs of five colours; the pink "phase seam" scrawls are nearly gone |
| Real relief | `scripts/world/facade_relief.gd`, `building_relief.gdshader` | near the camera the glass lies 0.16 to 0.78 m behind the wall; one MultiMesh of boxes in front, painted by the same code, grows out of the wall with distance (no pop). All tiers but LOW+ |
| Window joinery | `scripts/world/window_units.gd` | frames, mullions, sills, heads, stone rings (MED and up) |
| Architecture | `scripts/world/arch_detail.gd`, `detail_kit.gd`, `detail_kit.gdshader` | per building, built on a worker thread: entrances, shop fronts, cornices, quoins, balconies, bays, turrets, fire escapes, docks, sun shades, braces, pipes, laundry, roof edge |
| Shaped setbacks | `building_meshes.gd` `PLAN` | cut and rounded corners on four classes; colliders are convex there, parapets and roof clutter follow |
| Landmarks | `city_landmarks.gd` | HARBOUR LIGHT, SUN CLOCK, ORCHARD TOWER, HALO GATE for the four outer zones |
| Superseded | `city_facade.gd`, nine kinds of `city_kit_window.gd` | random balconies and frames off the window grid: shown on LOW+ only |

Switches for fail-first runs: `W150R_OLD=1` (relief), `W150A_OLD=1` (architecture), `W150S_OLD=1` (shaped setbacks), `W150T_OLD=1` (trains, stations, vegetation off the rails).

## Trains and stations
`train_art.gd` (car meshes per type, livery and tier, a far stand-in), `train_show.gd` (doors, passengers, driver, sway, sparks, wind, lamp), `station_show.gd` (roofs, halls, benches, boards,
clock, gates, travellers), `pixel_text.gd` (lettering as geometry), `ride_people.gd`. `TrainKit` still owns lengths, colliders, seats, ladders. Trees no longer grow on the tracks (`veg_scatter.gd` `on_railway`).

## Look bot
`tools/w150_city.sh TAG QUALITY OUTDIR` with `W150_VIEWS`, `W150_HOURS`, `W150_WEATHER` (`tests/dev_w150_city.gd`): every zone at street level, wall, door, roof; every train outside, cab, inside; every station.
