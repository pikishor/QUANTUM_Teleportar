class_name FireFx
extends Node3D
## w150-fire: FIRE WITH BODY. Every burning place (a fire field, a burning wreck, a burning stall, the pieces a blast throws) is one source of ONE MultiMesh (one draw call, none while nothing burns):
## a glowing bed, layered flame tongues with turbulence and a hot core, embers that climb, and a smoke column that rises, drifts downwind, darkens and catches the fire's light from below
## (assets/shaders/fx_flames.gdshader does the motion: no per-frame particle work). The nearest sources light the walls, the street and the people with flickering lamps, and on HIGH the air
## over the nearest fire shimmers. A source grows, burns, and burns out. W150F_OLD=1: no node, the wave 149 flames only.

const SHADER := preload("res://assets/shaders/fx_flames.gdshader")
const SOURCES := [6, 10, 14, 24]
const SMOKE := [5, 8, 11, 16]
const TONGUES := [6, 10, 15, 22]
const EMBERS := [6, 16, 28, 48]
const LIGHTS := [1, 2, 3, 5]
const MAX_QUADS := 24 * 87
const GROW := 0.7              ## s to reach full size
const DIE := 2.5               ## s of burning out

static var instance: FireFx = null

var sources: Dictionary = {}          ## key -> {p, r, born, until, seed}
var lights: Array[OmniLight3D] = []
var quads := 0
var _mm: MultiMesh
var _node: MultiMeshInstance3D
var _t := 0.0
var _clock := 0.0
var _heat := false


## The game scene is gone: so are its flames, nothing stays behind in the FX autoload.
static func drop() -> void:
	instance = null
	RenderingServer.global_shader_parameter_set(&"fire_lamp", Vector4.ZERO)
	if FX == null:
		return
	for n in FX.get_children():
		if n is FireFx:
			n.queue_free()


static func shared() -> FireFx:
	if is_instance_valid(instance):
		return instance
	if not DamageLedger.on or FX == null:
		return null
	var n := FireFx.new()
	n.name = &"FireFx"
	instance = n
	FX.add_child(n)
	return n


static func clear_all() -> void:
	if is_instance_valid(instance):
		instance.sources.clear()
		instance.rebuild()


## Keeps the fire `key` burning at `pos` (`radius` m) for `secs` more seconds.
static func feed(key: Variant, pos: Vector3, radius: float, secs: float) -> void:
	var f := shared()
	if f != null:
		f.add(key, pos, radius, secs)


func add(key: Variant, pos: Vector3, radius: float, secs: float) -> void:
	var s: Dictionary = sources.get(key, {})
	if s.is_empty():
		var cap: int = SOURCES[tier_now()]
		while sources.size() >= cap:                    # full: the fire that ends first makes room
			var worst: Variant = null
			for k: Variant in sources:
				if worst == null or float(sources[k]["until"]) < float(sources[worst]["until"]):
					worst = k
			sources.erase(worst)
		s = {"ceil": ceiling_over(pos), "born": _clock, "seed": fposmod(pos.x * 0.173 + pos.z * 0.611, 1.0)}
	s["p"] = pos
	s["r"] = radius
	s["until"] = _clock + maxf(secs, 0.1) + DIE
	sources[key] = s
	_t = 0.0
	set_process(true)


static func tier_now() -> int:
	return 3 if Ultra.on() else clampi(Game.quality, 0, 2)


## Metres from a fire to the ceiling over it: indoors the smoke spreads under it, the flames stop at it, no wind leans on them. 1000 under the open sky.
func ceiling_over(pos: Vector3) -> float:
	var vp := get_viewport()
	if vp == null or vp.world_3d == null:
		return 1000.0
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.4, 0.0), pos + Vector3(0.0, 12.0, 0.0), Game.L_WORLD)
	var h := vp.world_3d.direct_space_state.intersect_ray(q)
	if not h.is_empty():
		return maxf((h["position"] as Vector3).y - pos.y, 1.2)
	return 3.2 if DamageLedger.place != 0 else 1000.0


## How close the nearest fire is to `p`, 0 (none or far) .. 1 (at its edge): the vibration of standing at a fire.
static func heat_at(p: Vector3) -> float:
	if not is_instance_valid(instance):
		return 0.0
	var best := 0.0
	for s: Dictionary in instance.sources.values():
		var d := (s["p"] as Vector3).distance_to(p) - float(s["r"])
		best = maxf(best, clampf(1.0 - d / 3.5, 0.0, 1.0) * instance._strength(s))
	return best


## Whether anything burns within `r` m of `p`.
static func near(p: Vector3, r: float) -> bool:
	if is_instance_valid(instance):
		for s: Dictionary in instance.sources.values():
			if (s["p"] as Vector3).distance_to(p) < r:
				return true
	return false


func live() -> int:
	return sources.size()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	quad.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = MAX_QUADS
	_mm.visible_instance_count = 0
	_node = MultiMeshInstance3D.new()
	_node.name = "Flames"
	_node.multimesh = _mm
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.custom_aabb = AABB(Vector3(-6000.0, -100.0, -6000.0), Vector3(12000.0, 800.0, 12000.0))
	_node.visible = false
	add_child(_node)
	for i in LIGHTS[3]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.52, 0.18)
		l.shadow_enabled = false
		l.omni_attenuation = 1.3
		l.visible = false
		add_child(l)
		lights.append(l)
	Game.new_game.connect(clear_all)
	Game.respawn.connect(clear_all)
	set_process(not sources.is_empty())


func _process(delta: float) -> void:
	_clock += delta
	_t -= delta
	if _t <= 0.0:
		_t = 0.1
		rebuild()
	var k := 0
	for l in lights:
		if l.visible:
			var ph := _clock * 11.0 + float(k) * 2.1
			l.light_energy = float(l.get_meta(&"e", 2.0)) * (0.82 + 0.12 * sin(ph) + 0.09 * sin(ph * 2.7 + 1.3) + 0.06 * sin(ph * 5.9))
		k += 1
	var l0 := lights[0]
	RenderingServer.global_shader_parameter_set(&"fire_lamp", Vector4(l0.global_position.x, l0.global_position.y, l0.global_position.z, l0.light_energy if l0.visible else 0.0))


func _strength(s: Dictionary) -> float:
	return clampf((_clock - float(s["born"])) / GROW, 0.15, 1.0) * clampf((float(s["until"]) - _clock) / DIE, 0.0, 1.0)


func _put(i: int, pos: Vector3, size: Vector2, kind: int, seed_v: float, power: float, rad: float, top := 1.0e9) -> void:
	_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size.x, size.y, size.x)), pos))
	_mm.set_instance_color(i, Color(clampf((top - pos.y) / 20.0, 0.0, 1.0), 1.0, 1.0, power))          # r: metres to the ceiling / 20 (1 = open sky)
	_mm.set_instance_custom_data(i, Color(seed_v, float(kind), rad, size.y))


func rebuild() -> void:
	for k: Variant in sources.keys():
		if _clock >= float(sources[k]["until"]):
			sources.erase(k)
	var tier := tier_now()
	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam != null else Vector3.ZERO
	var order: Array = sources.values()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["p"] as Vector3).distance_squared_to(cp) < (b["p"] as Vector3).distance_squared_to(cp))
	var n := 0
	var rng := RandomNumberGenerator.new()
	# smoke of every fire first (it lies behind the flames), far fires first
	for pass_i in 2:
		for j in range(order.size() - 1, -1, -1):
			var s: Dictionary = order[j]
			var st := _strength(s)
			var p: Vector3 = s["p"]
			var top := p.y + float(s["ceil"])
			var r := clampf(float(s["r"]), 0.35, 6.0)
			rng.seed = int(float(s["seed"]) * 100000.0) + pass_i
			if pass_i == 0:
				var m: int = SMOKE[tier]
				for i in m:
					if n >= MAX_QUADS:
						break
					var a := rng.randf() * TAU
					var off := Vector3(cos(a), 0.0, sin(a)) * r * 0.3 * rng.randf()
					_put(n, p + off + Vector3(0.0, r * 0.7, 0.0), Vector2.ONE * (r * 1.25 + 0.5), 3, (float(i) + rng.randf() * 0.4) / float(m), st, r, top)
					n += 1
				continue
			if n >= MAX_QUADS:
				break
			_put(n, p + Vector3(0.0, 0.06, 0.0), Vector2(r * 2.3, r * 2.3), 0, float(s["seed"]), st, r)          # the glowing bed
			n += 1
			var tongues: int = TONGUES[tier]
			for i in tongues:
				if n >= MAX_QUADS:
					break
				var a := float(i) * 2.399 + rng.randf()
				var d := r * 0.82 * sqrt((float(i) + 0.3) / float(tongues))
				var h := (0.55 + r * 0.72) * (1.2 - 0.6 * d / r) * rng.randf_range(0.7, 1.3) * (0.4 + 0.6 * st)
				h = minf(h, float(s["ceil"]) * 0.95)
				var w := h * rng.randf_range(0.5, 0.72)
				_put(n, p + Vector3(cos(a) * d, h * 0.44, sin(a) * d), Vector2(w, h), 1, rng.randf(), st, r)
				n += 1
			for i in int(EMBERS[tier]):
				if n >= MAX_QUADS:
					break
				var a := rng.randf() * TAU
				_put(n, p + Vector3(cos(a), 0.0, sin(a)) * r * 0.7 * rng.randf() + Vector3(0.0, 0.4, 0.0), Vector2.ONE * rng.randf_range(0.04, 0.09), 2, rng.randf(), st, r, top)
				n += 1
	quads = n
	_mm.visible_instance_count = n
	_node.visible = n > 0
	var li := 0
	for s: Dictionary in order:
		if li >= int(LIGHTS[tier]):
			break
		var p: Vector3 = s["p"]
		if p.distance_to(cp) > 90.0:
			continue
		var r := float(s["r"])
		var l := lights[li]
		l.global_position = p + Vector3(0.0, 1.0 + r * 0.45, 0.0)
		l.omni_range = 5.0 + r * 3.5
		l.set_meta(&"e", (1.6 + r * 0.55) * _strength(s))
		l.visible = true
		li += 1
	for i in range(li, lights.size()):
		lights[i].visible = false
	_shimmer(order, cam, tier)
	if sources.is_empty():
		set_process(false)
		RenderingServer.global_shader_parameter_set(&"fire_lamp", Vector4.ZERO)


## HIGH and above: the air over the nearest fire shimmers (the post film's heat haze), unless an explosion is using it.
func _shimmer(order: Array, cam: Camera3D, tier: int) -> void:
	var ex: Object = FX.explosions
	if ex != null and bool(ex.get(&"_heat_on")):
		_heat = false
		return
	var v := Vector4.ZERO
	if tier >= 2 and cam != null and not order.is_empty():
		var s: Dictionary = order[0]
		var p: Vector3 = (s["p"] as Vector3) + Vector3(0.0, float(s["r"]) * 1.3, 0.0)
		var d := cam.global_position.distance_to(p)
		if d < 45.0 and not cam.is_position_behind(p):
			var vs := get_viewport().get_visible_rect().size
			var sp := cam.unproject_position(p) / vs
			v = Vector4(sp.x, sp.y, clampf(float(s["r"]) * 1.6 / maxf(d, 3.0), 0.05, 0.35), 0.4 * _strength(s))
	if v.w > 0.0 or _heat:
		RenderingServer.global_shader_parameter_set(&"fx_heat", v)
	_heat = v.w > 0.0
