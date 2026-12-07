class_name ArtDirection
extends RefCounted
## w140-visuals: ONE look for the whole world, "neon noir, real light". Every place shares the same tone curve (AgX: a bright sign or a sunlit snow
## field rolls off without the ACES hue skew, which pushed neon blue to purple and sunlit sand to yellow-white) and the same cool shadow side; what
## changes per biome is the air: the haze colour, the tint of the sun and the sky, and a small exposure / saturation / contrast trim, so the desert
## reads warm and dusty, the forest green and soft, the mountains cold and crisp (no blown-out snow), the coast bright and cyan, and the city stays
## the teal and sodium of the night street. DayNight.apply() eases the grade of the biome under the camera in (a few seconds, never a cut) and applies
## it on top of the hour; night keeps most of the city's palette everywhere (the grade's weight falls to NIGHT_KEEP).
## No draws, no triangles, no textures: Environment values and the sky shader's colours only.
## W140V_OLD=1: the wave 139 look (ACES, no biome grade, no LOW terrain variation, the old chase lens over low walls).

const OLD_ENV := "W140V_OLD"
static var old := OS.get_environment(OLD_ENV) == "1"

## The tone curve of the look (Mobile and Compatibility alike).
const TONEMAP := Environment.TONE_MAPPER_AGX
const AGX_CONTRAST := 1.28          ## a little more than AgX's neutral 1.25: the night street keeps its punch
const AGX_WHITE := 10.0             ## scene-linear white: neon (HDR emission 3..8) keeps a hue instead of clipping to white
const AGX_LIFT := 1.08              ## AgX sits darker than ACES in the mid tones: a brightness trim after the curve brings the street back to the old mean luma (the
                                    ## exposure itself stays DayNight's: tests/test_visual_fixes2.gd holds the published base exposure to DayNight.exposure_for)
const AGX_SATURATION := 1.12        ## ... and it is less saturated: the grade's saturation multiplies this
## Cars v2 paint (car_paint.gdshader): by day the paint's own light floor is this share of its night value, and the clear coat shows a horizon line.
const PAINT_DAY_GLOW := 0.4
const PAINT_HORIZON := 1.0
const NIGHT_KEEP := 0.35            ## share of a biome grade that stays at full night

## Per biome (TerrainBase ids; city = the plateau). Colours are sRGB like every Environment colour. fog = the day haze (it replaces DayNight.FOG_DAY),
## sun / sky = multipliers of the sun colour and of the sky's mid + horizon colours, exposure / sat / contrast = multipliers of the base values.
const GRADES := {
	&"city": {"fog": Color(0.52, 0.62, 0.72), "sun": Color(1.0, 1.0, 1.0), "sky": Color(1.0, 1.0, 1.0), "exposure": 1.0, "sat": 1.0, "contrast": 1.0},
	&"desert": {"fog": Color(0.80, 0.67, 0.52), "sun": Color(1.0, 0.92, 0.80), "sky": Color(1.10, 0.98, 0.86), "exposure": 0.88, "sat": 1.06, "contrast": 1.05},
	&"forest": {"fog": Color(0.48, 0.60, 0.55), "sun": Color(1.0, 0.97, 0.86), "sky": Color(0.94, 1.03, 0.99), "exposure": 1.06, "sat": 1.08, "contrast": 1.05},
	&"mountain": {"fog": Color(0.64, 0.72, 0.84), "sun": Color(0.96, 0.98, 1.04), "sky": Color(0.92, 1.0, 1.12), "exposure": 0.82, "sat": 0.95, "contrast": 1.09},
	&"beach": {"fog": Color(0.62, 0.77, 0.85), "sun": Color(1.0, 0.95, 0.86), "sky": Color(0.97, 1.04, 1.08), "exposure": 0.92, "sat": 1.08, "contrast": 1.03},
	&"ocean": {"fog": Color(0.55, 0.70, 0.81), "sun": Color(1.0, 0.96, 0.90), "sky": Color(0.96, 1.03, 1.08), "exposure": 0.94, "sat": 1.06, "contrast": 1.03},
	&"plains": {"fog": Color(0.68, 0.69, 0.60), "sun": Color(1.0, 0.95, 0.84), "sky": Color(1.02, 1.0, 0.95), "exposure": 0.96, "sat": 1.05, "contrast": 1.04},
}
const KEYS := ["fog", "sun", "sky", "exposure", "sat", "contrast"]
const EASE := 0.9                   ## per second: how fast the grade follows the camera into another biome (about 3 s to 95 %)


static func grade(biome: StringName) -> Dictionary:
	return GRADES.get(biome, GRADES[&"city"])


## The biome the camera is in (the city plateau first: cheap, and the streets never take a terrain grade).
static func biome_at(pos: Vector3) -> StringName:
	if TerrainHeight.city_distance(pos.x, pos.z) <= 0.0:
		return &"city"
	return TerrainBase.biome_at(pos.x, pos.z, TerrainHeight.height_at(pos.x, pos.z))


## a -> b by t (0..1), every key.
static func mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k: String in KEYS:
		var va: Variant = a[k]
		out[k] = (va as Color).lerp(b[k], t) if va is Color else lerpf(float(va), float(b[k]), t)
	return out


## True while grade `a` is visibly away from `b` (DayNight keeps its fast tick until it is not).
static func apart(a: Dictionary, b: Dictionary) -> bool:
	for k: String in KEYS:
		var va: Variant = a[k]
		if va is Color:
			var cb: Color = b[k]
			if absf(va.r - cb.r) + absf(va.g - cb.g) + absf(va.b - cb.b) > 0.006:
				return true
		elif absf(float(va) - float(b[k])) > 0.002:
			return true
	return false


## The grade toward the city's by night: at full night only NIGHT_KEEP of the biome's own grade is left.
static func at_night(g: Dictionary, night: float) -> Dictionary:
	return mix(g, GRADES[&"city"], night * (1.0 - NIGHT_KEEP))


## The tone curve of the look on an Environment (CityEnv.build); `base_exposure` is the exposure before the curve's own lift (the Compatibility lift).
static func apply_tone(e: Environment, base_exposure: float) -> void:
	if old:
		return
	e.tonemap_mode = TONEMAP
	e.tonemap_agx_contrast = AGX_CONTRAST
	e.tonemap_agx_white = AGX_WHITE
	e.tonemap_exposure = base_exposure
	e.adjustment_brightness = AGX_LIFT
	e.adjustment_saturation = AGX_SATURATION
	e.set_meta(&"sat_base", AGX_SATURATION)


## --- terrain relief on LOW (assets/shaders/terrain.gdshader `relief`) -----------------------------------------------------------------------------------------

const RELIEF_NEAR := Vector2(25.0, 75.0)    ## metres from the lens: full relief .. none (LOW only; MED / HIGH keep their own 30 .. 130 m bump)


## The terrain material(s) of TerrainWorld (near chunks and far tiles), once when built.
static func terrain(m: ShaderMaterial) -> void:
	if m == null:
		return
	m.set_shader_parameter(&"relief", 0.0 if old else 1.0)
	m.set_shader_parameter(&"relief_near", RELIEF_NEAR)


## Mirror of terrain.gdshader's bump strength (per unit of luminance, before bump_k) at `dist` metres from the lens, read from material `m`'s uniforms.
static func relief_strength(m: ShaderMaterial, dist: float) -> float:
	var det = m.get_shader_parameter(&"detail")
	var rel = m.get_shader_parameter(&"relief")
	var rn = m.get_shader_parameter(&"relief_near")
	if det == null or float(det) > 0.5:
		var t := clampf((dist - 30.0) / 100.0, 0.0, 1.0)
		return 0.09 * (1.0 - t * t * (3.0 - 2.0 * t))
	if rel == null or float(rel) < 0.5:
		return 0.0
	var near: Vector2 = rn if rn is Vector2 else RELIEF_NEAR
	var u := clampf((dist - near.x) / (near.y - near.x), 0.0, 1.0)
	return 0.09 * (1.0 - u * u * (3.0 - 2.0 * u))
