class_name WorldMoodW143
extends RefCounted
## w143-visuals-world: the city read as a toy box (Visuals 4 / World 5): every distance was lit by the same flat haze. This wave spends no draws, no triangles
## and no texture memory (the LOW 95/100 and MED 278k/280k gates are full): it shapes the AIR only, Environment values DayNight sets with its tick.
##  - sun scatter: the haze in front of the sun glows in the sun's colour (a warm golden canyon by day, strongest low at dawn / dusk), so depth has a light side and a shadow side
##  - street mist: at twilight the height fog layer thickens a little (a lived-in morning / evening air), thinner under overcast (the weather has its own fog)
##  - aerial depth: the distance haze separates far towers from near ones a bit more by day
## (Written in the w143 visuals-world worktree, left uncommitted there; adopted and wired into DayNight by w144-hero-city.)
## LOW+ keeps its flat fog (no aerial perspective, no height layer: those passes are off there). W143W_OLD=1 = the wave 142 air.

const SCATTER_MAX := 0.32          ## fog_sun_scatter at a clear low sun (0..1)
const SCATTER_NOON := 0.14         ## ... at a clear noon
const MIST_TWILIGHT := 1.9         ## height-fog density multiplier at full twilight
const AERIAL_DAY := 0.34           ## fog_aerial_perspective by clear day (was 0.2 always)


static func old() -> bool:
	return OS.get_environment("W143W_OLD") == "1"


## sun scatter by night amount `n` (0 day..1 night), twilight `tw` (0..1), overcast `oc` (0..1).
static func scatter(n: float, tw: float, oc: float) -> float:
	if old():
		return 0.0
	var day := 1.0 - clampf(n * 1.4, 0.0, 1.0)
	return lerpf(SCATTER_NOON, SCATTER_MAX, clampf(tw, 0.0, 1.0)) * day * (1.0 - 0.8 * clampf(oc, 0.0, 1.0))


## Height fog density factor at twilight `tw`, overcast `oc`.
static func mist(tw: float, oc: float) -> float:
	if old():
		return 1.0
	return lerpf(1.0, MIST_TWILIGHT, clampf(tw, 0.0, 1.0) * (1.0 - 0.6 * clampf(oc, 0.0, 1.0)))


static func aerial(n: float) -> float:
	if old():
		return 0.2
	return lerpf(AERIAL_DAY, 0.2, clampf(n, 0.0, 1.0))


## Every DayNight tick, after the fog colour. `lowplus`: the flat-fog tier.
static func apply(e: Environment, n: float, tw: float, oc: float, lowplus: bool) -> void:
	e.fog_sun_scatter = scatter(n, tw, oc)
	if lowplus:
		return
	e.fog_aerial_perspective = aerial(n)
	e.fog_height_density = 0.03 * mist(tw, oc)
