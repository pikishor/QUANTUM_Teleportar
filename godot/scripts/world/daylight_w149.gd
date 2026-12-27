class_name DaylightW149
extends RefCounted
## w149-look: noon looks like noon. In score_w147 the day frames read "hazy and washed out", for three reasons found in the code:
##   1. the height fog was 8 m deep: a camera at 1.8 m sits inside it, so EVERY pixel, the hero's own boots included, got about a quarter of flat haze whatever its distance;
##   2. the facades, the ground and the props carry their NIGHT paint (albedo 0.05 to 0.1, with a constant blue "neon bounce" emission on top): in the sun they stayed dusk-dark and milky;
##   3. the window glass mirrored a constant night haze, so a street at noon had no sky in it.
## This layer lowers the haze top and thins the distance haze by day, gives the sun a real key against the blue shade, and publishes `day_look` (0 night .. 1 clear noon): the shaders of
## the buildings, the ground, the props, the people and the cars turn their night lifts off with it and show their day paint and the sky in the glass.
## No node, no draw, no triangle, no texture. At night `day_look` is 0 and nothing changes. W149_OLD=1 = the wave 148 day.

const PARAM := &"day_look"
const HAZE_TOP_NIGHT := 8.0        ## metres (CityEnv: fog_height)
const HAZE_TOP_DAY := 0.6          ## a thin film over the road, not a bath up to the third floor
const AIR_DAY := 0.42              ## share of the distance haze left at a clear noon
const KEY_DAY := 1.55              ## the sun's key (linear), on top of WorldMoodW145: written into the light's colour, its energy stays the published one
const KEY_LOW := 1.12              ## ... and with the sun low over the roofs (it meets the walls and the cars head-on: at the full key they burnt out to white)
const KEY_WHITE := 0.55            ## how far the noon key goes from the amber of the city mood towards white (the grey street read as sand)
const HERO_KEY_DAY := 0.36         ## share of the hero's own key light (it comes from the camera, made for a dark street) left at noon: at the full key his face burnt out to orange and his plates to white
const HERO_RIM_DAY := 0.60
const SAT_DAY := 1.06
const CON_DAY := 1.07
const SHADE_DAY := 0.62            ## share of the tier's real shadow left in full day (MED / HIGH; LOW has no shadow map). At the full 0.9 the street a new game starts in, a canyon whose
                                   ## floor the sun does not reach at any afternoon hour, stood navy blue on a phone on MED or HIGH while the same street on LOW was lit

static var _old := OS.get_environment("W149_OLD") == "1"
static var thin := 1.0             ## the factor in the published fog density now: TerrainWorld culls by the haze without it (else a clear noon drew the terrain 2.4 times as far)
static var now := 0.0              ## the last published value


static func register() -> void:
	RenderingServer.global_shader_parameter_add(PARAM, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)


static func old() -> bool:
	return _old


## 0 at night .. 1 at a clear noon. Low sun keeps most of its mist (the golden street of the evening), a covered sky keeps the light level but not the hard key.
static func amount(n: float, tw: float, oc: float) -> float:
	if _old:
		return 0.0
	return (1.0 - clampf(n * 1.25, 0.0, 1.0)) * (1.0 - 0.55 * clampf(tw, 0.0, 1.0)) * (1.0 - 0.35 * clampf(oc, 0.0, 1.0))


## What the Weather multiplies its distance haze with (a covered or rainy sky keeps its haze).
static func air(n: float, tw: float, oc: float) -> float:
	return lerpf(1.0, AIR_DAY, amount(n, tw, oc) * (1.0 - clampf(oc, 0.0, 1.0) * 0.8))


static func air_now() -> float:
	var dn := DayNight.current
	if _old or dn == null or not is_instance_valid(dn):
		return 1.0
	return air(dn.night, DayNight.twilight(dn.hour), float(DayNight.OVERCAST.get(Weather.current, 0.0)))


## Every DayNight tick, last (after WorldMoodW145).
static func apply(e: Environment, sun: DirectionalLight3D, n: float, tw: float, oc: float, lowplus: bool, tier := 1) -> void:
	var k := amount(n, tw, oc)
	now = k
	RenderingServer.global_shader_parameter_set(PARAM, k)
	e.fog_height = lerpf(HAZE_TOP_NIGHT, HAZE_TOP_DAY, k)
	if sun != null:
		sun.shadow_opacity = float(PostFx2.SHADOW[clampi(tier, 0, 2)]["opacity"]) * lerpf(1.0, SHADE_DAY, k)
	if k <= 0.0:
		return
	if sun != null:
		var c := sun.light_color.srgb_to_linear()
		var g := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
		c = c.lerp(Color(g, g, g), KEY_WHITE * k)
		var m := lerpf(1.0, lerpf(KEY_LOW, KEY_DAY, smoothstep(0.45, 0.80, sun.basis.z.y)), k * (1.0 - 0.8 * clampf(oc, 0.0, 1.0)))
		sun.light_color = Color(c.r * m, c.g * m, c.b * m).linear_to_srgb()
	if lowplus or ArtDirection.old:
		return
	e.adjustment_saturation *= lerpf(1.0, SAT_DAY, k)
	e.adjustment_contrast *= lerpf(1.0, CON_DAY, k)
