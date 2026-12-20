class_name WorldMoodW145
extends RefCounted
## w145-city-world: street light with a key and a shade (score_w144: "the city outside a blast is the same flat low-poly toy-box"; "the mood change is small").
## By day the sky's ambient (1.6 of energy) outshone the sun's key (1.35): every face of every box got nearly the same light, which is what reads as a toy model.
## This layer, applied by DayNight after its own values each tick, moves the balance a little toward the sun by day (it fades out toward night and under overcast, where
## the ambient IS the light), and gives the day air a little more density and colour so that far blocks sit back in the haze. Tried and measured at 844x390 LOW: an
## ambient of x0.3 only darkened the whole street (LOW has no shadow map, the key is the height-map march), so the shift is kept small:
##   ambient x AMB_DAY, sun x SUN_DAY (clear day), height-fog density x FOG_DAY, saturation x SAT_DAY, contrast x CON_DAY.
## Environment and light values only: no node, no draw, no triangle, no texture. LOW+ keeps its own flat look (no colour pass there). W145M_OLD=1 = the wave 144 light.

const AMB_DAY := 0.85
const SUN_DAY := 1.12
const FOG_DAY := 1.35
const SAT_DAY := 1.08
const CON_DAY := 1.06


static func old() -> bool:
	return OS.get_environment("W145M_OLD") == "1"


## How much of the day grade applies: 1 at a clear day, 0 at night, smaller under overcast.
static func amount(n: float, oc: float) -> float:
	if old():
		return 0.0
	return (1.0 - clampf(n * 1.25, 0.0, 1.0)) * (1.0 - 0.7 * clampf(oc, 0.0, 1.0))


## Every DayNight tick, after the ambient, the sun and the grade are set. `lowplus`: the flat tier keeps its look.
static func apply(e: Environment, sun: DirectionalLight3D, n: float, oc: float, lowplus: bool) -> void:
	var k := amount(n, oc)
	if k <= 0.0:
		return
	e.ambient_light_energy *= lerpf(1.0, AMB_DAY, k)
	if sun != null:
		sun.light_energy *= lerpf(1.0, SUN_DAY, k)
	if lowplus:
		return
	e.fog_height_density *= lerpf(1.0, FOG_DAY, k)          # WorldMoodW143 sets it every tick (the weather owns the distance fog)
	if not ArtDirection.old:                                 # DayNight sets the grade every tick only then (else it would compound)
		e.adjustment_saturation *= lerpf(1.0, SAT_DAY, k)
		e.adjustment_contrast *= lerpf(1.0, CON_DAY, k)
