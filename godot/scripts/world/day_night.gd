class_name DayNight
extends Node
## Time of day (F5): one 12-minute cycle (CYCLE seconds = 24 game hours). It moves the single directional light (moon at night, sun by day),
## recolours the sky / fog / ambient, drives the global shader parameter `night` (0 day .. 1 night) that building windows and the baked lamp pools read,
## and nudges traffic and crowd density by the hour. No extra lights, no extra draws; LOW updates once a second.
## Freeze: UiSettings.s_freeze_time (settings) or `frozen`. The clock only advances while Game.state is play.

const CYCLE := 720.0
const START_HOUR := 21.0
const NIGHT_PARAM := &"night"
## The night amount last published to the shader global. RenderingServer.global_shader_parameter_get is editor-only: a real renderer logs an error on every call (356 in a 30 s soak under
## software Vulkan, tests/test_soak_systems.gd), so readers use this instead (1.0 until the first apply, like the old null fallback).
static var night_now := 1.0
const SKY_DAY := {"zenith": Color(0.10, 0.24, 0.52), "mid": Color(0.30, 0.46, 0.72), "horizon": Color(0.60, 0.70, 0.80)}
const SKY_DUSK := Color(0.95, 0.52, 0.30)
const SUN_COLOR := Color(1.0, 0.90, 0.74)
const FOG_DAY := Color(0.52, 0.62, 0.72)

var hour := START_HOUR
## w137-world: the hour is saved (Progress [weather] hour). `pending_hour` >= 0 is a loaded hour waiting for the city's DayNight node (load before the world exists).
static var pending_hour := -1.0
static var current: DayNight


## The hour in force (the live node's, else a loaded one that waits, else the start hour).
static func hour_now() -> float:
	if current != null and is_instance_valid(current):
		return current.hour
	return pending_hour if pending_hour >= 0.0 else START_HOUR


## A loaded hour: applied to the live node, or kept for the next one.
static func restore_hour(h: float) -> void:
	if current != null and is_instance_valid(current) and current.env_owner != null:
		current.set_hour(h)
	else:
		pending_hour = fposmod(h, 24.0)
var frozen := false
var env_owner: RefCounted                   ## the city's CityEnv (sun, sky_mat, env)
var ambient: Node                           ## the living city, gets set_density()
var tier := 1
var density := 1.0
var night := 1.0                            ## last applied night_amount
var _acc := 99.0
var _night_base := {}
var _fog_night := Color.BLACK
var _amb_night := 1.6
var _glow_base := 1.0
var mood := Color.WHITE                     ## last applied window mood (tint rgb, lit share a)
var _density_applied := -1.0


## 0 (full day) .. 1 (full night) for an hour 0..24: dusk 17:30-19:30, dawn 4:30-6:30.
static func night_amount(h: float) -> float:
	h = fposmod(h, 24.0)
	var dawn := smoothstep(4.5, 6.5, h)
	var dusk := smoothstep(17.5, 19.5, h)
	return clampf(1.0 - dawn + dusk, 0.0, 1.0)


## 0..1, how close to sunrise / sunset (warm horizon).
static func twilight(h: float) -> float:
	h = fposmod(h, 24.0)
	return maxf(1.0 - absf(h - 6.0) / 1.6, maxf(1.0 - absf(h - 18.5) / 1.6, 0.0))


## Traffic and crowd multiplier by hour: rush hours busiest, small hours quietest (0.7 .. 1.12).
static func density_for(h: float) -> float:
	h = fposmod(h, 24.0)
	var rush := maxf(1.0 - absf(h - 8.5) / 2.0, maxf(1.0 - absf(h - 17.5) / 2.0, 0.0))
	var deep := maxf(1.0 - absf(h - 3.0) / 3.0, 0.0)
	return 1.0 + 0.12 * rush - 0.3 * deep         # exactly 1.0 at START_HOUR


## Unit vector towards the light (sun in the day, moon at night): rises in the east at 6, sets at 18, the moon the other way round.
static func light_dir(h: float) -> Vector3:
	h = fposmod(h, 24.0)
	var a := (fposmod(h - 6.0, 12.0) / 12.0) * PI
	return Vector3(cos(a) * 0.8, maxf(sin(a), 0.0) * 0.95 + 0.12, -0.55).normalized()


## Cloud overcast 0..1 per weather state (cloud deck density and sun dimming).
const OVERCAST := {&"clear": 0.0, &"overcast": 0.8, &"drizzle": 0.85, &"rain": 0.95, &"storm": 1.0, &"fog": 0.7}


## Sky look for an hour, weather state and tier: the values written to sky.gdshader (testable without a renderer).
static func sky_look(h: float, weather: StringName, level: int) -> Dictionary:
	var n := night_amount(h)
	var oc: float = OVERCAST.get(weather, 0.0)
	return {"day": 1.0 - n, "overcast": oc, "twilight_amount": twilight(h),
		"aurora_amount": n * (1.0 - oc) * (0.0 if level == 0 else 1.0) if n > 0.6 else 0.0,
		"planet_amount": smoothstep(0.7, 1.0, n) * (1.0 - oc * 0.8),
		"skyline_amount": 0.0, "lod": 0.0 if level == 0 else 1.0,
		"cloud_cover": clampf(lerpf(0.5, 0.78, n) + oc * 0.3, 0.0, 0.95),
		"star_amount": 0.55 * smoothstep(0.55, 1.0, n) * (1.0 - oc * 0.85),
		"probe_w": probe_weights(h, oc), "probe_amount": PROBE_AMOUNT[clampi(level, 0, 2)]}


## Real-HDRI light probes of the sky (assets/textures/sky_probe_{dusk,night,overcast}.png): which of them is in play at an hour under an overcast amount: x dusk, y night, z overcast.
## Dusk around sunrise / sunset, night after dark (faded out under cloud), overcast by weather; the weights are not normalised (the shader averages what is on).
static func probe_weights(h: float, oc: float) -> Vector3:
	var n := night_amount(h)
	var tw := twilight(h)
	var day_clear := (1.0 - n) * (1.0 - tw)
	return Vector3(tw, n * (1.0 - oc * 0.5), maxf(oc * 0.9, 0.0) * (0.35 + 0.65 * day_clear))


## Overall strength of the probes per tier: the procedural look stays in charge (the probes colour the horizon, the street glow and the radiance).
const PROBE_AMOUNT := [0.45, 0.5, 0.55]


## Tone-mapper exposure for an hour and weather: nearly constant (0.94 by day .. 1.0 at night, a touch more under heavy overcast), so day, dusk,
## night and weather all land in one exposure band. DayNight.apply() writes it as the Environment meta `base_exposure`, which Weather scales for lightning.
static func exposure_for(h: float, weather: StringName) -> float:
	var n := night_amount(h)
	var oc: float = OVERCAST.get(weather, 0.0)
	return lerpf(0.94, 1.0, n) * (1.0 + 0.05 * oc)


## w140-visuals: eases `grade` toward the grade of the camera's biome (or `biome_override`) by the time since the last apply (0 = a jump: set_hour, setup)
## and returns it with the night share applied. W140V_OLD=1: the city grade everywhere (no change from the wave 139 look).
func _step_grade(n: float) -> Dictionary:
	if ArtDirection.old:
		return ArtDirection.grade(&"city")
	var b := biome_override
	if b == &"":
		var vp := get_viewport() if is_inside_tree() else null
		var cam := vp.get_camera_3d() if vp != null else null
		b = ArtDirection.biome_at(cam.global_position) if cam != null else grade_biome
	# w140 checker: the ease starts at the tick that sees the new biome (LOW ticks once a second: a whole second of easing in one frame was a visible cut),
	# and while the grade is on its way apply() ticks every GRADE_TICK seconds (see _process_body), so no single frame moves it far.
	var dt := minf(_grade_dt, GRADE_TICK) if b != grade_biome else _grade_dt
	grade_biome = b
	var target := ArtDirection.grade(b)
	var k := 1.0 if _grade_dt <= 0.0 else 1.0 - exp(-ArtDirection.EASE * dt)
	grade = ArtDirection.mix(grade, target, k)
	grade_moving = ArtDirection.apart(grade, target)
	if not grade_moving:
		grade = target
	return ArtDirection.at_night(grade, n)


static func clock_text(h: float) -> String:
	h = fposmod(h, 24.0)
	return "%02d:%02d" % [int(h), int((h - floorf(h)) * 60.0)]


var _exposure_base := 1.0
## w140-visuals (ArtDirection): the biome grade in force (eased toward the biome under the camera), the biome it heads for, and a forced biome (tests, look-dev; &"" = the camera's).
var grade: Dictionary = ArtDirection.grade(&"city")
var grade_biome: StringName = &"city"
var biome_override: StringName = &""
var _grade_dt := 0.0
const GRADE_TICK := 0.1                 ## seconds between apply() calls while the grade eases to a new biome (any tier)
var grade_moving := false               ## the grade has not reached the camera's biome yet


func setup(owner_env: RefCounted, level: int) -> void:
	env_owner = owner_env
	tier = level
	_night_base = {"zenith_color": Color(0.003, 0.008, 0.018), "mid_color": Color(0.045, 0.062, 0.100), "horizon_color": Color(0.20, 0.27, 0.34),
		"star_amount": 0.55, "moon_color": Color(0.70, 0.82, 1.0)}      # the defaults of sky.gdshader
	var e := env_owner.get("env") as Environment
	_fog_night = e.fog_light_color
	_amb_night = e.ambient_light_energy
	_glow_base = e.glow_strength
	_exposure_base = e.tonemap_exposure
	_acc = 99.0
	current = self
	if pending_hour >= 0.0:
		hour = pending_hour
		pending_hour = -1.0
	apply()


func set_tier(level: int) -> void:
	tier = level


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	apply()


func _process(delta: float) -> void:
	var t0 := PerfTimers.start()
	_process_body(delta)
	PerfTimers.stop(PerfTimers.WORLD, t0)


func _process_body(delta: float) -> void:
	if env_owner == null:
		return
	var freeze := frozen or UiSettings.s_freeze_time
	if not freeze and Game.is_playing():
		hour = fposmod(hour + delta * 24.0 / CYCLE * FirstLight.rate(hour, delta), 24.0)        # w149: the first afternoon of a new game lasts longer
	_acc += delta
	if _acc >= (GRADE_TICK if grade_moving else (1.0 if tier == 0 else 0.25)):
		_grade_dt = _acc
		_acc = 0.0
		apply()
		_grade_dt = 0.0


func apply() -> void:
	if env_owner == null:
		return
	var n := night_amount(hour)
	var tw := twilight(hour)
	var sky := env_owner.get("sky_mat") as ShaderMaterial
	var e := env_owner.get("env") as Environment
	var sun := env_owner.get("sun") as DirectionalLight3D
	night = n
	night_now = n
	var g := _step_grade(n)
	RenderingServer.global_shader_parameter_set(NIGHT_PARAM, n)
	mood = LightingPolish.window_mood(hour)
	RenderingServer.global_shader_parameter_set(LightingPolish.MOOD_PARAM, Vector4(mood.r, mood.g, mood.b, mood.a))
	e.glow_strength = _glow_base * LightingPolish.glow_for(n, tier)
	PostFx2.apply_env(e, n, tier)                      # filmic white point, bloom threshold and AO by time of day
	var d := light_dir(hour)
	CitySunShadow.set_sun(d, n, float(OVERCAST.get(Weather.current, 0.0)))     # w143: the buildings' height-map shadows follow the sun
	sun.transform = Transform3D(Basis.looking_at(-d, Vector3.UP), Vector3.ZERO)
	var warm := SUN_COLOR.lerp(SKY_DUSK, tw)
	sun.light_color = warm.lerp(Color(0.58, 0.72, 1.0), n) * (g["sun"] as Color)
	sun.light_energy = lerpf(1.35, 0.9, n) * (1.0 - 0.35 * tw * (1.0 - n))
	sky.set_shader_parameter(&"moon_dir", d)
	sky.set_shader_parameter(&"moon_color", warm.lerp(_night_base["moon_color"], n))
	sky.set_shader_parameter(&"moon_radius", lerpf(0.06, 0.045, n))
	var look := sky_look(hour, Weather.current, tier)
	for k in look:
		sky.set_shader_parameter(StringName(k), look[k])
	sky.set_shader_parameter(&"sun_dir", d)
	sky.set_shader_parameter(&"sun_color", warm)
	for pair in [["zenith_color", "zenith"], ["mid_color", "mid"], ["horizon_color", "horizon"]]:
		var c: Color = (SKY_DAY[pair[1]] as Color).lerp(_night_base[pair[0]], n)
		if pair[0] != "zenith_color":
			c = c.lerp(SKY_DUSK, tw * 0.45 * (1.0 - absf(n - 0.5) * 0.6)) * (g["sky"] as Color)
		sky.set_shader_parameter(StringName(pair[0]), c)
	var fog_day: Color = FOG_DAY if ArtDirection.old else g["fog"]
	var fogc := fog_day.lerp(_fog_night * (g["sky"] as Color), n).lerp(SKY_DUSK * 0.6, tw * 0.3)
	var oc: float = look["overcast"]
	var grey := fogc.get_luminance()
	e.fog_light_color = fogc.lerp(Color(grey, grey, grey * 1.04), oc * 0.45)
	e.fog_sky_affect = lerpf(0.2, 0.5, oc)
	WorldMoodW143.apply(e, n, tw, oc, LowPlus.on() and tier == 0)     # w143 / w144: sun scatter, twilight mist, aerial depth (Environment values only, no draws)
	e.ambient_light_energy = lerpf(_amb_night * 0.85, _amb_night, n)
	WorldMoodW145.apply(e, sun, n, oc, LowPlus.on() and tier == 0)        # w145: by day the sun is the key and the sky the fill (no draws)
	e.set_meta(&"base_exposure", exposure_for(hour, Weather.current) * _exposure_base * float(g["exposure"]))
	if not ArtDirection.old:
		e.adjustment_saturation = float(e.get_meta(&"sat_base", 1.0)) * float(g["sat"])
		e.adjustment_contrast = float(e.get_meta(&"contrast_base", e.adjustment_contrast)) * float(g["contrast"])
	DaylightW149.apply(e, sun, n, tw, oc, LowPlus.on() and tier == 0, tier)     # w149: clear day air, a real sun, the day paint of the shaders (`day_look`)
	density = density_for(hour)
	if ambient != null and absf(density - _density_applied) > 0.02 and ambient.has_method(&"set_density"):
		_density_applied = density
		ambient.call(&"set_density", density)
