# w150-city: buildings outside, trains, ULTRA tier

## ULTRA tier (ready, other parts may use it)
- `Game.quality` stays 2, flag `Game.ultra`; ask `Ultra.on()` or `Ultra.pick(high_value, ultra_value)` (`scripts/common/ultra.gd`). `Game.tier_index()` is 4, label ULTRA.
- Switch: chip in OPTIONS > GRAPHICS, `Game.set_tier_index(4)`, `--quality=3`. Any `Game.set_quality(n)` leaves it.
- Budget: `PerfProbe.ULTRA_BUDGET` (300 draws, 1,200,000 triangles). `tools/perf_report.sh 3`.
- Never automatic. `AutoQuality` leaves it under 30 FPS for 4 s or with the battery at 46 C or more for 6 s.
- `quality_changed` also fires on HIGH <-> ULTRA.
