class_name TrainShow
extends Node3D
## w150: everything of a train that is only to be seen, heard and felt (TrainArt makes the meshes): the modelled cars with a light far version, sliding doors, passengers and the driver in the car
## nearest the hero, lamps, sway, sparks at the wheels and the pantograph, wind on the roof, the beat of passing masts. Train keeps the timetable, the bodies and the hits.

const People := preload("res://scripts/rail/ride_people.gd")
const Kit := preload("res://scripts/world/detail_kit.gd")
const NEAR_R := 110.0
const NEAR_LOW := 60.0
const PEOPLE_R := 34.0
const DOOR_T := 0.9                      ## seconds a door takes
const MAST := 40.0                       ## metres between catenary masts

static var on := OS.get_environment("W150T_OLD") != "1"

var train: Train
var doors_open := 0.0                    ## 0 shut .. 1 open (the platform doors of the whole train)
var _mesh: Array[MeshInstance3D] = []    ## near cars
var _far: Array[MeshInstance3D] = []
var _leaves: MultiMeshInstance3D
var _leaf_of: Array = []                 ## [car, pos, dir]
var _near_open := PackedFloat32Array()   ## a door the hero stands in opens for him
var _people: People
var _people_car := -1
var _lamp: SpotLight3D
var _wind: AudioStreamPlayer
var _tier := -2
var _t := 0.0
var _spark_t := 0.0
var _mast_u := 0.0
var _was_open := false


func setup(t: Train) -> void:
	train = t
	name = "Show"
	top_level = true
	t.add_child(self)
	Game.quality_changed.connect(func(_q: int) -> void: _tier = -2)


func tier() -> int:
	return 3 if Ultra.on() else Game.quality


## The cars of the tier (built when the train first comes into range: six trains of ten cars would cost a start).
func _dress() -> void:
	_tier = tier()
	for m in _mesh + _far:
		m.queue_free()
	_mesh.clear()
	_far.clear()
	if _leaves != null:
		_leaves.queue_free()
		_leaves = null
	_leaf_of.clear()
	_drop_people()
	var leaf: Mesh = null
	var at := (NEAR_LOW if _tier == 0 else NEAR_R) * (1.8 if _tier == 3 else 1.0)
	for i in train.cars.size():
		var c: Dictionary = train.cars[i]
		(c["mesh"] as MeshInstance3D).visible = false            # the collision kit's own boxes stay as the fallback (W150T_OLD=1)
		for far in 2:
			var art := TrainArt.car(c["type"], train.kind, i, _tier if far == 0 else -1)
			var mi := MeshInstance3D.new()
			mi.mesh = art["mesh"]
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (_tier >= 3 and far == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if far == 0:
				mi.visibility_range_end = at
				_mesh.append(mi)
				if leaf == null and art["leaf"] != null:
					leaf = art["leaf"]
				for lf: Dictionary in art["leafs"]:
					_leaf_of.append([i, lf["pos"], float(lf["dir"]), float(lf["side"])])
			else:
				mi.visibility_range_begin = at
				_far.append(mi)
			(c["root"] as Node3D).add_child(mi)
	TrainArt.clear(_tier)
	if leaf != null:
		_leaves = MultiMeshInstance3D.new()
		_leaves.multimesh = MultiMesh.new()
		_leaves.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_leaves.multimesh.mesh = leaf
		_leaves.multimesh.instance_count = _leaf_of.size()
		_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_leaves.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 100, 800))
		add_child(_leaves)
	_near_open.resize(_leaf_of.size())
	_near_open.fill(0.0)


func hide_all() -> void:
	visible = false
	_drop_people()
	if _wind != null:
		_wind.stop()


func step(delta: float, hero: Vector3) -> void:
	if not on:
		return
	visible = true
	if _tier != tier():
		_dress()
	_t += delta
	var v := train.speed()
	var stop := int(train.state["stop"])
	var left := float(train.state["dwell_left"])
	var want := stop >= 0 and v < 0.05 and left > DOOR_T + 1.2 and not train.derailed
	if want != _was_open:
		_was_open = want
		if hero.is_finite() and train.centre().distance_to(hero) < 120.0:
			Sfx.play_at(&"door_open" if want else &"door_close", train.centre() + Vector3(0, 2, 0), -2.0)
			if train.centre().distance_to(hero) < 30.0:
				Haptics.play(&"door", 0.7)
	doors_open = move_toward(doors_open, 1.0 if want else 0.0, delta / DOOR_T)
	_place_leaves(hero, delta)
	_sway(v)
	_effects(delta, v, hero)
	_tick_people(delta, hero)
	_lights(hero)


func _place_leaves(hero: Vector3, delta: float) -> void:
	if _leaves == null:
		return
	var close := hero.is_finite() and train.centre().distance_to(hero) < train.length * 0.5 + NEAR_R
	_leaves.visible = close
	if not close:
		return
	_leaves.global_position = train.centre()
	var o := _leaves.global_position
	var mm := _leaves.multimesh
	for k in _leaf_of.size():
		var e: Array = _leaf_of[k]
		var xf := (_mesh[int(e[0])] as Node3D).global_transform
		var p: Vector3 = e[1]
		var w := xf * (p + Vector3(0, 1.6, 0))
		var mine := 1.0 if hero.is_finite() and Vector2(w.x - hero.x, w.z - hero.z).length() < 1.9 and absf(hero.y - w.y) < 2.6 else 0.0
		_near_open[k] = move_toward(_near_open[k], mine, delta * 2.4)
		var s := smoothstep(0.0, 1.0, maxf(doors_open, _near_open[k]))
		var q := p + Vector3(float(e[3]) * 0.075 * minf(s * 6.0, 1.0), 0.0, float(e[2]) * 0.84 * s)
		var m := xf * Transform3D(Basis.IDENTITY if float(e[3]) > 0.0 else Basis(Vector3.UP, PI), q)
		m.origin -= o
		mm.set_instance_transform(k, m)


## A hair of roll and bounce with the speed: the picture of the car, never its floor collider.
func _sway(v: float) -> void:
	var k := clampf(v / 24.0, 0.0, 1.3) * (0.35 if train.kind == &"maglev" else 1.0)
	for i in _mesh.size():
		var a := _t * 2.1 + float(i) * 1.3
		var xf := Transform3D(Basis(Vector3.BACK, (sin(a) * 0.0065 + sin(a * 2.7) * 0.003) * k), Vector3(sin(a * 0.8) * 0.012 * k, absf(sin(_t * 9.0 + float(i))) * 0.007 * k, 0.0))
		_mesh[i].transform = xf
		_far[i].transform = xf


func _effects(delta: float, v: float, hero: Vector3) -> void:
	if not Game.is_playing() or not hero.is_finite():
		return
	var d := train.centre().distance_to(hero)
	if d > train.length * 0.5 + 70.0:
		if _wind != null and _wind.playing:
			_wind.stop()
		return
	var riding: Dictionary = RailWorld.instance.car_under(hero) if RailWorld.instance != null else {}
	var mine: bool = not riding.is_empty() and riding["train"] == train
	_spark_t -= delta
	if _spark_t <= 0.0 and v > 9.0:
		_spark_t = randf_range(0.25, 1.3) / (1.0 + v * 0.03)
		var i := randi() % train.cars.size()
		var root := train.cars[i]["root"] as Node3D
		var l := float(train.cars[i]["len"])
		if train.kind == &"maglev":
			FX.burst(root.global_transform * Vector3([-1.3, 1.3].pick_random(), 0.15, randf_range(-l, l) * 0.35), Color(0.35, 0.85, 1.0), 5, 5.0, 0.25, 2.0, 0.5)
		else:
			FX.burst(root.global_transform * Vector3([-0.78, 0.78].pick_random(), 0.08, l * 0.5 - 3.2), Color(1.0, 0.72, 0.25), 9, 7.0, 0.35, 9.0, 0.5)
			if train.cars[0]["type"] == &"loco_electric" and randf() < 0.6:
				FX.burst((train.cars[0]["root"] as Node3D).global_transform * Vector3(0, 6.0, -2.3), Color(0.65, 0.85, 1.0), 10, 6.0, 0.25, 8.0, 0.6)
	if v < 3.0 and absf(v) > 0.3 and int(train.state["stop"]) < 0 and train.kind != &"maglev" and _spark_t < 0.1:
		FX.burst((train.cars[0]["root"] as Node3D).global_transform * Vector3(0.78, 0.1, 0.0), Color(1.0, 0.6, 0.2), 6, 4.0, 0.3, 9.0, 0.5)          # the brakes bite
	# the beat of the masts while the hero rides
	if mine:
		_mast_u += v * delta
		if _mast_u > MAST:
			_mast_u = fmod(_mast_u, MAST)
			if v > 8.0:
				Sfx.play(&"melee_whip", lerpf(-22.0, -12.0, clampf(v / 30.0, 0.0, 1.0)))
	# wind: loud on the roof, a murmur in an open door
	var lp: Vector3 = riding.get("local", Vector3.ZERO)
	var outside: bool = mine and lp.y > TrainKit.ROOF_Y - 0.8
	if outside and v > 4.0:
		if _wind == null:
			var st := Sfx.variants_of(&"wind")
			if not st.is_empty():
				_wind = AudioStreamPlayer.new()
				if st[0] is AudioStreamOggVorbis:
					(st[0] as AudioStreamOggVorbis).loop = true
				_wind.stream = st[0]
				_wind.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
				add_child(_wind)
		if _wind != null and not Sfx.muted:
			_wind.volume_db = lerpf(-20.0, -2.0, clampf(v / 30.0, 0.0, 1.0))
			_wind.pitch_scale = lerpf(0.8, 1.35, clampf(v / 30.0, 0.0, 1.0))
			if not _wind.playing:
				_wind.play()
		if _spark_t > 0.1 and fposmod(_t, 0.12) < delta:              # streaks of air past the hero
			var xf: Transform3D = riding["xf"]
			var fwd := (xf.basis.z * (-1.0 if train.lane_dir() > 0 else 1.0)).normalized()
			var a := hero + xf.basis.x * randf_range(-3.0, 3.0) + Vector3(0, randf_range(0.3, 3.0), 0) + fwd * 9.0
			FX.tracer(a, a - fwd * randf_range(4.0, 8.0), Color(0.75, 0.85, 0.95, 0.35))
	elif _wind != null and _wind.playing:
		_wind.stop()


func _drop_people() -> void:
	if _people != null and is_instance_valid(_people):
		_people.queue_free()
	_people = null
	_people_car = -1


## Passengers in the car nearest the hero (and its driver): the street's own people, one draw call.
func _tick_people(delta: float, hero: Vector3) -> void:
	if not InteriorPeople.available() or not hero.is_finite():
		return
	var best := -1
	var bd := PEOPLE_R
	for i in train.cars.size():
		var c: Dictionary = train.cars[i]
		if not bool((c["spec"] as Dictionary)["hollow"]) and not String(c["type"]).begins_with("loco"):
			continue
		var lp := (c["root"] as Node3D).global_transform.affine_inverse() * hero
		var d := Vector2(maxf(absf(lp.x) - 1.5, 0.0), maxf(absf(lp.z) - float(c["len"]) * 0.5, 0.0)).length() + absf(lp.z) * 0.02
		if d < bd - (4.0 if i != _people_car and _people_car >= 0 else 0.0):
			bd = d
			best = i
	if best != _people_car:
		_drop_people()
		if best >= 0:
			_board(best)
	if _people != null:
		_people.tick(delta)


func _board(i: int) -> void:
	_people_car = i
	var c: Dictionary = train.cars[i]
	var spec: Dictionary = c["spec"]
	_people = People.new()
	_people.setup(1 if _tier >= 2 else 0, Color(1.0, 0.92, 0.8))
	_people.layers = 1
	_mesh[i].add_child(_people)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91 + i * 17 + int(train.phase)
	var type: StringName = c["type"]
	var l := float(c["len"])
	match type:
		&"loco_electric":
			_people.add_patron(Vector3(0.5, TrainKit.FLOOR + 0.05, -l * 0.5 + 2.55), 0.0, &"watch", 5)
		&"loco_diesel":
			_people.add_patron(Vector3(0.55, TrainKit.FLOOR + 0.05, -l * 0.5 + 2.95), 0.0, &"watch", 7)
		&"maglev_cab":
			_people.add_patron(Vector3(0.0, TrainKit.FLOOR - 0.12, -l * 0.5 + 4.45), 0.0, &"watch", 9)
	if not bool(spec["hollow"]):
		return
	var seats: Array = spec["seats"]
	var n := 0
	var want: int = [5, 8, 9, 15][clampi(_tier, 0, 3)]
	var k := rng.randi() % 3
	while k < seats.size() and n < want:
		var s: Vector3 = seats[k]
		var back := 1.0 if (k / 2) % 2 == 0 else -1.0
		_people.add_patron(Vector3(signf(s.x) * (1.10 if rng.randf() < 0.7 else 0.64), TrainKit.FLOOR, s.z - back * 0.02), 0.0 if back > 0.0 else PI, [&"sit", &"sit", &"watch", &"sit_drink"][rng.randi() % 4], rng.randi())
		n += 1
		k += 1 + rng.randi() % 3
	for d: float in spec["doors"]:                                     # somebody stands at every door, holding the pole
		for q in (2 if _tier > 0 else 1):
			_people.add_patron(Vector3([-0.55, 0.52][q], TrainKit.FLOOR, d + [-1.15, 1.2][q]), rng.randf_range(-2.0, 2.0), [&"phone", &"talk", &"stand"][rng.randi() % 3], rng.randi())


func _lights(hero: Vector3) -> void:
	var near := hero.is_finite() and train.front().distance_to(hero) < 160.0 and Game.quality >= 1 and not train.derailed
	if near and _lamp == null:
		_lamp = SpotLight3D.new()
		_lamp.spot_range = 60.0
		_lamp.spot_angle = 16.0
		_lamp.light_color = Color(1.0, 0.94, 0.82)
		_lamp.shadow_enabled = false
		add_child(_lamp)
	if _lamp == null:
		return
	var night := 1.0 - DaylightW149.now
	_lamp.visible = near and night > 0.25
	if _lamp.visible:
		_lamp.light_energy = 5.0 * night
		var lead := train.cars.size() - 1 if train.lane_dir() > 0 else 0
		var xf := (train.cars[lead]["root"] as Node3D).global_transform
		var fwd := -xf.basis.z
		_lamp.global_transform = Transform3D(Basis.looking_at(fwd + Vector3(0, -0.06, 0), Vector3.UP), xf * Vector3(0, 2.4, -float(train.cars[lead]["len"]) * 0.5 - 0.3))
