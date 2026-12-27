class_name Weather
extends Node
## Weather state machine (F6): clear, overcast, drizzle, rain, storm, fog. A child of the Atmosphere (created in its _ready).
## It only picks targets for the existing hooks: Atmosphere.set_weather(rain, wetness) (rain streaks, wet ground, the Sfx beds, wind and thunder
## all follow the rain value), the world Environment's fog density and a lightning flash (a short exposure kick, storm only).
## Gameplay reads static helpers: sight_mult() (enemy awareness range), snipe_mult() (sniper range), flash (0..1).
## The cycle timers run only while Game.state == &"play". set_state() (TEST MENU) overrides immediately; the saved state is Progress's [weather] key.

const STATES: Array[StringName] = [&"clear", &"overcast", &"drizzle", &"rain", &"storm", &"fog"]
## rain, wetness, fog (multiplier of the base density), sight (enemy awareness multiplier), snipe (sniper range multiplier), dwell (seconds, min/max)
const PRESETS := {
	&"clear": {"rain": 0.0, "wet": 0.25, "fog": 1.0, "sight": 1.0, "snipe": 1.0, "dwell": Vector2(90, 180)},
	&"overcast": {"rain": 0.0, "wet": 0.4, "fog": 1.3, "sight": 1.0, "snipe": 1.0, "dwell": Vector2(60, 120)},
	&"drizzle": {"rain": 0.35, "wet": 0.6, "fog": 1.4, "sight": 0.95, "snipe": 1.0, "dwell": Vector2(60, 120)},
	&"rain": {"rain": 0.7, "wet": 0.85, "fog": 1.6, "sight": 0.88, "snipe": 0.95, "dwell": Vector2(60, 150)},
	&"storm": {"rain": 1.0, "wet": 1.0, "fog": 2.0, "sight": 0.8, "snipe": 0.85, "dwell": Vector2(40, 80)},
	&"fog": {"rain": 0.0, "wet": 0.5, "fog": 4.0, "sight": 0.9, "snipe": 0.6, "dwell": Vector2(60, 120)},
}
## Next-state choices per state (cycle).
const NEXT := {
	&"clear": [&"overcast", &"fog"], &"overcast": [&"drizzle", &"clear", &"fog"], &"drizzle": [&"rain", &"overcast"],
	&"rain": [&"storm", &"drizzle", &"overcast"], &"storm": [&"rain"], &"fog": [&"overcast", &"clear"],
}

static var current: StringName = &"rain"       ## the state in force (the game starts in the Atmosphere's steady rain)
static var flash := 0.0                         ## 0..1 lightning flash level
static var cycle_enabled := true

var atmosphere: Atmosphere
var fog_mult := 1.0                             ## eased fog multiplier
var strikes := 0                                ## lightning strikes so far (tests wait on this counter)
var _dwell := 60.0
var _strike_in := 6.0
var _env: Environment
var _base_fog := -1.0
var _base_exposure := 1.0


## w134-world (owner round 9: "from above it looks very hazy not clear"): the haze is a ground layer. The street keeps its density; a camera AIR_START m and more above the
## ground gets at most AIR_K / height of density (the ground straight below and the near-to-mid land stay clear: about 35 % haze at 2.5 times the height) and never less than the
## tier's AIR_FLOOR (the far horizon still fades, and the terrain's fog culling, TerrainWorld.vis_dist = 5 / density, stays bounded: 10 km LOW, 12.5 km MED, 14 km HIGH).
##   W134H_OLD=1 = the old haze (the same density at every height).
static var AIR_OLD := OS.get_environment("W134H_OLD") == "1"
const AIR_START := 30.0
const AIR_K := 0.17
const AIR_FLOOR := [0.0005, 0.0004, 0.00035]
## w135-polish (critic w134: "LOW: the city from 150 / 400 m milky at some sun angles, rooftops only as neon outlines"): the haze's light was the same at every hour while
## the light on the roofs follows the sun (N.L of a low morning or evening sun is a third of noon's): the veil of haze outshone the city. From the air the haze's light now follows
## the light the ground gets (air_light: sun energy x sun height + the sky's ambient, against noon's), eased in over AIR_START .. AIR_START + AIR_BLEND m of camera height, never
## below AIR_LIGHT_MIN. The street (ground level) keeps its haze as it was. W135H_OLD=1 = the wave 134 haze light.
static var AIR_LIGHT_OLD := OS.get_environment("W135H_OLD") == "1"
const AIR_BLEND := 60.0
const AIR_LIGHT_MIN := 0.3
const AIR_AMB := 0.35                          ## the sky's share of a roof's light (the ambient, for the sun-height term)
const AIR_DIM := 0.6                           ## by day the haze seen from above (looking down through a thin layer) is this much dimmer than the haze along the street


## The density cap for a camera `alt` m above the ground (INF near the ground).
static func air_cap(alt: float, tier: int) -> float:
	if alt <= AIR_START:
		return INF
	return maxf(float(AIR_FLOOR[clampi(tier, 0, 2)]), AIR_K / alt)


## The haze light from the air at hour h: the light a roof gets (sun energy x the sun's height + the sky's ambient) against noon's (1 at noon, about 0.6 at 8 h, 0.5 at 17 h)
## x AIR_DIM; night keeps 1 (its own haze).
static func air_light(h: float) -> float:
	var n := DayNight.night_amount(h)
	var tw := DayNight.twilight(h)
	var lit := func(hh: float, nn: float, tt: float) -> float:
		var e := lerpf(1.35, 0.9, nn) * (1.0 - 0.35 * tt * (1.0 - nn))
		return e * maxf(DayNight.light_dir(hh).y, 0.0) + AIR_AMB
	var k: float = lit.call(h, n, tw) / lit.call(12.0, 0.0, 0.0)
	return lerpf(clampf(k, AIR_LIGHT_MIN, 1.0) * AIR_DIM, 1.0, n)


## The haze's light energy factor for a camera `alt` m over the ground at hour h (1 on the street; air_light high up).
static func air_light_k(alt: float, h: float) -> float:
	if AIR_LIGHT_OLD or AIR_OLD:
		return 1.0
	var t := clampf((alt - AIR_START) / AIR_BLEND, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return lerpf(1.0, air_light(h), t)


func _cam_alt() -> float:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return 0.0
	var cp := cam.global_position
	return cp.y - maxf(TerrainHeight.height_at(cp.x, cp.z), 0.0)


static func sight_mult() -> float:
	return float(PRESETS[current]["sight"])


static func snipe_mult() -> float:
	return float(PRESETS[current]["snipe"])


static func classify(rain: float) -> StringName:
	return &"clear" if rain < 0.08 else (&"drizzle" if rain < 0.55 else (&"rain" if rain < 0.9 else &"storm"))


func _ready() -> void:
	atmosphere = get_parent() as Atmosphere
	if pending != &"":
		current = pending
		pending = &""
	set_state(current, true)


## Saved state to apply when the node is created after load_file().
## Own generator: the weather must not shift the global random sequence (world layout, traffic) that the rest of the game and the perf probe depend on.
var _rng := RandomNumberGenerator.new()


static var pending: StringName = &""


func set_state(s: StringName, instant := false) -> void:
	if not PRESETS.has(s):
		return
	current = s
	var p: Dictionary = PRESETS[s]
	var d: Vector2 = p["dwell"]
	_dwell = _rng.randf_range(d.x, d.y)
	_strike_in = _rng.randf_range(4.0, 10.0)
	if atmosphere:
		atmosphere.set_weather(float(p["rain"]), float(p["wet"]), instant)
	if instant:
		fog_mult = float(p["fog"])
		_apply_env()


func _process(delta: float) -> void:
	var p: Dictionary = PRESETS[current]
	var target := float(p["fog"])
	if fog_mult != target:
		fog_mult = target if absf(fog_mult - target) < 0.005 else lerpf(fog_mult, target, 1.0 - exp(-delta / 4.0))
	if Game.state != &"play":
		_apply_env()
		return
	if cycle_enabled:
		_dwell -= delta
		if _dwell <= 0.0:
			var opts: Array = NEXT[current]
			set_state(opts[_rng.randi() % opts.size()])
	if current == &"storm":
		_strike_in -= delta
		if _strike_in <= 0.0:
			strike()
	_roof_k = move_toward(_roof_k, 1.0 if _sheltered() else 0.0, delta * 3.0)
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 4.0)
	_apply_env()


## The state in force stays for at least `secs` more seconds of play.
func hold(secs: float) -> void:
	_dwell = maxf(_dwell, secs)


## One lightning flash (storm; also callable by tests).
func strike() -> void:
	strikes += 1
	flash = 0.0 if _sheltered() else 1.0               # w137-world: no white flash of the whole tower floor / shop / room every 5-16 s of a storm
	_strike_in = _rng.randf_range(5.0, 16.0)


## w137-world: the lens is under a roof the player walked under (tower floor, street shop, USE room): no lightning flash, and the room's air is the clear state's
## (the storm's fog made a tower floor hazy). `_roof_k` eases the fog over a third of a second at the doorway.
var _roof_k := 0.0


func _sheltered() -> bool:
	if not WorldW137.fix("roof"):
		return false
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return InteriorGameplay.active
	return WorldW137.sheltered(cam.global_position)


func _apply_env() -> void:
	if _env == null:
		var vp := get_viewport()
		_env = vp.world_3d.environment if vp and vp.world_3d else null
		if _env == null:
			return
		_base_fog = _env.fog_density
		_base_exposure = _env.tonemap_exposure
	var roof := _sheltered()
	if roof:
		flash = 0.0
	var fm := lerpf(fog_mult, minf(fog_mult, float(PRESETS[&"clear"]["fog"])), _roof_k)
	var dens := _base_fog * fm * lerpf(1.0, 0.3, TerrainWorld.fog_zone)      # thinner haze in the outskirts so the mountains read
	if not AIR_OLD:
		dens = minf(dens, air_cap(_cam_alt(), Game.quality) * fm)                 # w134-world: clear air from above (fly, heli, plane, high viewpoints)
	DaylightW149.thin = lerpf(DaylightW149.air_now(), 1.0, TerrainWorld.fog_zone)      # w149: the streets of a clear day have thin air; the open country keeps its own (its budgets are measured with it)
	dens *= DaylightW149.thin
	_env.fog_density = dens * (1.0 + MountainWeather.fog_boost)                         # thicker inside the cloud deck of the mountains
	if not _env.has_meta(&"fog_energy_base"):
		_env.set_meta(&"fog_energy_base", _env.fog_light_energy)
	var city := Game.world as City
	var hour := city.day_night.hour if city != null and city.day_night != null else 12.0
	_env.fog_light_energy = float(_env.get_meta(&"fog_energy_base")) * air_light_k(_cam_alt(), hour)     # w135-polish: from the air the haze is lit like the ground under it
	var base: float = _env.get_meta(&"base_exposure", _base_exposure)
	_env.tonemap_exposure = base * (1.0 + (0.0 if UiSettings.s_reduce_flash else 0.7) * flash)
