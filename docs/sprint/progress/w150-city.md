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

## Frames (`w150-city/`, left Wave 149, right now unless said)
`streets_noon_high`, `trains_noon_high`, `dusk_high`, `night_high`; `roofs_stations_freight` (first row before / after, the rest now); `low_noon_night` (LOW, noon left, night right); `ultra_noon`.

## Perf gate (staged view, run tier by tier because one lock hold is under 10 minutes)
| Tier | Draws | Triangles | Death draws | Wave 149 |
|---|---|---|---|---|
| LOW | 95 / 100 | 123,788 / 160,000 | 109 / 115 | 96, 137,760 |
| MED | 126 / 140 | 252,082 / 280,000 | 139 / 150 | 123, 229,227 |
| HIGH | 147 / 160 | 415,747 / 430,000 | 159 / 170 | 142, 333,154 |
| ULTRA | 166 / 300 | 937,896 / 1,200,000 | 178 / 320 | new |

## Open
- A road of the airport crosses the platform of DESERT TERMINAL (`rail_net.gd` and `terrain_roads.gd` laid them there before this wave). The rails are no longer under sand.
- Station views in the forest are far over the HIGH triangle number (about 490,000 to 700,000; Wave 149: 405,000 to 565,000); the gate has no such view. Most of it is the forest.
- HIGH has 14,000 triangles left: the parts merged after this one should look at it. First things to cut: `ArchDetail.MAX_SHOWN`, `WindowUnits.CAP`.
- Nothing ran on a phone. ULTRA's step down by heat reads the battery sensor of Android; iPhones do not give it (there only the frame rate counts).
- Balconies, turrets and canopies have no colliders, like the ones they replace.

## Checker (wave 150)
- Fixed: shop awnings closed and lined (black wedges), panel joints on platform and tunnel concrete, darker tunnels, vending machine sides (9d1a2eee, 6cfe5c8b); a far skyline tower without a collider stood on SOUTH HALT's platform and filled the view: towers are now moved off lines and stations, none dropped (1f675bcb). `test_w150_check` (fail-first for the tower: W150T_OLD=1, 655 footprint points on the line).
- Rerun PASS, no script errors: `test_w150_ultra`, `test_w150_buildings`, `test_w150_trains`, `test_world`, `test_w149_roofs`, `test_w149_view_window`, `test_w143_blast_proof`, `test_ui_kit_screens` (the middle three before the tower fix). Fail-first: trains 2 of 10, buildings 6 of 16.
- Perf HIGH staged after all fixes: 147/160 draws, 417,219/430,000 triangles, OK. LOW, MED, ULTRA and airfield not rerun.
- No deleted files.
- Weak: distant blocks still plain; SUMMIT STATION is underground and the look bot cannot stand in it (no picture); station views far over the HIGH triangle number; motion of trains not judged.
