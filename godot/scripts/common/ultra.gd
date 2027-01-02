class_name Ultra
extends RefCounted
## ULTRA, the graphics tier above HIGH (wave 150). `Game.quality` stays 2 while it is on and the flag `Game.ultra` is set, so every table indexed by 0..2 keeps its HIGH value and a
## system that wants more asks `Ultra.on()` (or the shorter `Ultra.pick(high_value, ultra_value)`).
##   * Never chosen by the game: only the ULTRA chip in OPTIONS > GRAPHICS, a saved choice, `Game.set_tier_index(4)` or `--quality=3` switch it on.
##   * The game leaves it by itself: AutoQuality steps down to HIGH after STEP_FPS has not been reached for AutoQuality.LOW_FOR seconds, or when the phone reports HOT_C degrees.
##   * Its own budget is PerfProbe.ULTRA_BUDGET (300 draws, 1,200,000 triangles); LOW, MED and HIGH keep theirs.

const SHADOW := {"on": true, "dist": 190.0, "blur": 1.2, "nbias": 1.0, "opacity": 0.97}
const SHADOW_ATLAS := 4096
const POSITIONAL_ATLAS := 4096
const LOD_THRESHOLD := 0.8              ## px of error before a model takes a lower LOD (HIGH 1.5)
const STREAM_SCALE := 1.35              ## windows of the city's prop families and the street kit (HIGH 1.0)
const CHAR_SHADOW_RANGE := 45.0        ## HIGH 25
const LIGHT_RANGE := 60.0               ## HIGH 40
const STEP_FPS := 30.0
const HOT_C := 46.0                     ## the phone's own sensors: hotter than this for HOT_FOR seconds leaves ULTRA
const HOT_FOR := 6.0


static func on() -> bool:
	return Game.ultra and Game.quality >= 2


static func pick(high: float, ultra: float) -> float:
	return ultra if on() else high
