class_name InteriorPeople
extends MultiMeshInstance3D
## w149-freedom: the people of a room are the street's skinned people (AmbientCrowd's near / detailed mesh and clips), all of them in ONE MultiMesh (one draw call). Two sorts:
##   actors   the room's InteriorCivilian (vendor, civilians, hostage): they keep their own logic and place; only their box body is replaced by this drawing
##   patrons  the people who USE the room: they sit on its chairs and couches, dance on its floor, stand at its bar, watch its screens (placed from the room's own plan, InteriorDeeds.patron_spots)
## W149R_OLD=1 (or no skinned files / W147_OLD=1): nothing is made, the actors keep the box bodies and there are no patrons.

const CAP := 20
const LENS_R := 1.3
const AmbientCrowd := preload("res://scripts/ambient/ambient_crowd.gd")
const PATRONS_BY_TIER: Array[int] = [5, 9, 12]
const MB := preload("res://scripts/world/mesh_builder.gd")

static var off := OS.get_environment("W149R_OLD") == "1"
static var _light_tex: ImageTexture

var actors: Array = []              ## InteriorCivilian
var patrons: Array[Dictionary] = []  ## {pos, yaw, mode, seed, size, t, scared}
var drawn := 0
var _eye := Vector3.INF
var _buf := PackedFloat32Array()
var _ph := {}                       ## actor instance id -> {clip, was, blend, ph, last}
var _time := 0.0


static func available() -> bool:
	return not off and not AmbientCrowd.skin_files().is_empty()


func setup(tier: int, light: Color) -> void:
	var sk := AmbientCrowd.skin_files()
	var mesh: Mesh = sk["hi"] if tier >= 1 else sk["near"]
	multimesh = MB.new_multimesh(mesh, CAP, true, true)
	multimesh.visible_instance_count = 0
	_buf = MB.new_buffer(CAP, true, true)
	var m := ShaderMaterial.new()
	m.shader = load(AmbientCrowd.SKIN_SHADER)
	AmbientCrowd.skin_params(m)
	if _light_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_light_tex = ImageTexture.create_from_image(img)
	# the crowd shader lights a person from a baked light map of the streets: in a room it is one flat warm value of the room's own key colour
	var tint := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	tint.fill(Color(light.r * 0.14, light.g * 0.14, light.b * 0.14))
	m.set_shader_parameter(&"light_map", ImageTexture.create_from_image(tint))
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Interior.LIGHT_LAYER
	custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 10, 80))


## w150: a blast or a fire near them: they duck or film it (they went on chatting beside a burning sofa).
func _enter_tree() -> void:
	if not Game.exploded.is_connected(_on_blast):
		Game.exploded.connect(_on_blast)


func _exit_tree() -> void:
	if Game.exploded.is_connected(_on_blast):
		Game.exploded.disconnect(_on_blast)


## Where the people are (the node itself may stand at the world's origin: places are world coordinates).
func _centre() -> Vector3:
	if not patrons.is_empty():
		return patrons[0]["pos"]
	for c: Variant in actors:
		if is_instance_valid(c):
			return (c as Node3D).global_position
	return global_position


func _on_blast(pos: Vector3, radius: float) -> void:
	if pos.distance_to(_centre()) < 30.0 + radius:
		scare(9.0)


var _fire_t := 0.0


func _watch_fire(delta: float) -> void:
	_fire_t -= delta
	if _fire_t > 0.0:
		return
	_fire_t = 0.5
	if FireFx.near(_centre(), 18.0):
		scare(3.0)


func add_actor(c: InteriorCivilian) -> void:
	actors.append(c)
	c.drawn_by_people = true


func add_patron(at: Vector3, yaw: float, mode: StringName, seed_value: int) -> void:
	if patrons.size() + actors.size() >= CAP:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	patrons.append({"pos": at, "yaw": yaw, "mode": mode, "seed": (float(rng.randi() % 6) + 0.02 + 0.96 * rng.randf()) / 6.0, "size": 0.94 + 0.1 * rng.randf(), "t": rng.randf() * 20.0, "scared": 0.0})


## Gunfire, a robbery, a fight: every patron ducks for `seconds` (a dancer stops).
func scare(seconds := 8.0) -> void:
	for p in patrons:
		p["scared"] = maxf(float(p["scared"]), seconds)


## The patrons on the chair at `at` (flat, within `r` m) get up and go when `away`, or come back.
func make_room(at: Vector3, away: bool, r := 0.55) -> int:
	var n := 0
	for p in patrons:
		var q: Vector3 = p["pos"]
		var there := Vector2(q.x - at.x, q.z - at.z).length() < r
		if away and there:
			p["away"] = true
			n += 1
		elif not away:
			p.erase("away")
	return n


func scared_count() -> int:
	var n := 0
	for p in patrons:
		if float(p["scared"]) > 0.0:
			n += 1
	return n


## {clip, seated, dance, phone} of one patron now.
func patron_pose(p: Dictionary) -> Dictionary:
	var mode: StringName = p["mode"]
	var t := float(p["t"]) + _time
	var k := int(t / 7.0)
	if float(p["scared"]) > 0.0:
		# some duck, some hold a phone up to film it or to call the Authority
		if fposmod(float(p["seed"]) * 17.3, 1.0) < 0.35:
			return {"clip": AmbientCrowd.C_PHONE, "flags": 0.0, "amp": 0.0}
		return {"clip": AmbientCrowd.C_COWER, "flags": 0.0, "amp": 0.0}
	match mode:
		&"sit", &"watch":
			return {"clip": [AmbientCrowd.C_SIT, AmbientCrowd.C_SIT, AmbientCrowd.C_SIT_TALK, AmbientCrowd.C_SIT_PHONE][k % 4] if mode == &"sit" else AmbientCrowd.C_SIT, "flags": 4.0, "amp": 0.0}
		&"sit_drink":
			return {"clip": [AmbientCrowd.C_SIT_DRINK, AmbientCrowd.C_SIT_TALK, AmbientCrowd.C_SIT_DRINK][k % 3], "flags": 4.0, "amp": 0.0}
		&"dance":
			return {"clip": AmbientCrowd.C_WALK, "flags": 0.0, "amp": -2.0}
		&"talk":
			return {"clip": AmbientCrowd.C_TALK if (int(t / 4.0) + int(float(p["seed"]) * 100.0)) % 2 == 0 else AmbientCrowd.C_NOD, "flags": 2.0, "amp": 0.0}
		&"phone":
			return {"clip": AmbientCrowd.C_PHONE, "flags": 0.0, "amp": 0.0}
	return {"clip": [AmbientCrowd.C_IDLE, AmbientCrowd.C_FOLD, AmbientCrowd.C_IDLE, AmbientCrowd.C_PHONE][k % 4], "flags": 0.0, "amp": 0.0}


func tick(delta: float) -> void:
	_time += delta
	_dt = delta
	_watch_fire(delta)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_eye = cam.global_position if cam != null else Vector3.INF
	var n := 0
	for c: InteriorCivilian in actors:
		if not is_instance_valid(c) or not c.active or n >= CAP:
			continue
		var clip := AmbientCrowd.C_IDLE
		var moving := 0.0
		match c.state:
			&"wander":
				clip = AmbientCrowd.C_STROLL
				moving = InteriorCivilian.WALK
			&"flee", &"freed":
				clip = AmbientCrowd.C_RUN
				moving = InteriorCivilian.RUN
			&"cower":
				clip = AmbientCrowd.C_COWER
			_:
				if c.hands_up:
					clip = AmbientCrowd.C_COWER
				elif c.role == &"hostage" and not c.freed:
					clip = AmbientCrowd.C_COWER
				elif c.role == &"vendor":
					clip = [AmbientCrowd.C_TRAY, AmbientCrowd.C_TALK, AmbientCrowd.C_IDLE, AmbientCrowd.C_FOLD][int(_time / 6.0) % 4]
				else:
					var h := int(c.get_instance_id() % 7)
					clip = [AmbientCrowd.C_IDLE, AmbientCrowd.C_PHONE, AmbientCrowd.C_FOLD, AmbientCrowd.C_TALK][(int(_time / 8.0) + h) % 4]
		var id := c.get_instance_id()
		var st: Dictionary = _ph.get(id, {})
		if st.is_empty():
			st = {"clip": clip, "was": clip, "blend": 1.0, "ph": 0.0}
			_ph[id] = st
		if int(st["clip"]) != clip:
			st["was"] = st["clip"]
			st["clip"] = clip
			st["blend"] = 0.0
		st["blend"] = minf(1.0, float(st["blend"]) + delta / 0.3)
		if moving > 0.0:
			st["ph"] = fposmod(float(st["ph"]) + moving * delta / (1.9 if moving > 2.0 else 1.25), 1.0)
		var size := c.person_size
		_write(n, c.global_position, c.rotation.y, size, clip, int(st["was"]), float(st["blend"]), float(st["ph"]), c.person_seed, 0.0, 0.0)
		n += 1
	var i := 0
	for p in patrons:
		if n >= CAP:
			break
		if p.has("away"):
			continue
		p["scared"] = maxf(float(p["scared"]) - delta, 0.0)
		var pose := patron_pose(p)
		var at: Vector3 = p["pos"]
		var yaw := float(p["yaw"])
		var ph := 0.0
		var amp := float(pose["amp"])
		if amp < -1.5:
			var t := _time * 3.6 + float(p["seed"]) * 30.0
			at.y += absf(sin(t)) * 0.09
			at.x += sin(t * 0.5) * 0.18
			yaw += sin(t * 0.37) * 1.1
			ph = fposmod(_time * 1.3 + float(p["seed"]), 1.0)
		_write(n, at, yaw, float(p["size"]), int(pose["clip"]), int(pose["clip"]), 1.0, ph, float(p["seed"]), amp, float(pose["flags"]))
		n += 1
		i += 1
	drawn = n
	_solid_end(n)
	multimesh.buffer = _buf
	multimesh.visible_instance_count = n


## w150 (score_w149 bug 5: "people pass through the hero"): everybody in the room has a body that stops the hero and only him (the layer of the stunt ramps: no bullet, no camera arm, no guard meets it).
## One StaticBody3D, one upright cylinder a person; who sits is stopped by his chair already. W150C_OLD=1: he walks through them.
static var solid_people := OS.get_environment("W150C_OLD") != "1"
const BODY_R := 0.27
var _body: StaticBody3D
var _shape: CylinderShape3D
var solids := 0


func _solid_at(n: int, at: Vector3, flags: float) -> void:
	if not solid_people:
		return
	if _body == null:
		_body = StaticBody3D.new()
		_body.name = "PeopleBody"
		_body.collision_layer = FreedomData.RAMP_LAYER
		_body.collision_mask = 0
		_body.top_level = true
		add_child(_body)
		_shape = CylinderShape3D.new()
		_shape.radius = BODY_R
		_shape.height = 1.7
	while PhysicsServer3D.body_get_shape_count(_body.get_rid()) <= n:
		PhysicsServer3D.body_add_shape(_body.get_rid(), _shape.get_rid(), Transform3D(Basis(), Vector3(0.0, -500.0, 0.0)))
	var seated := flags >= 3.5 or _makes_way(n, at)
	PhysicsServer3D.body_set_shape_transform(_body.get_rid(), n, Transform3D(Basis(), at + Vector3(0.0, 0.85 if not seated else -500.0, 0.0)))


## w150 integration: who stands in the only way past a counter or through a door lets the hero by when he leans on him for a moment (two people in a doorway shut a whole room).
const LEAN := 0.3                   ## s of pushing
const WAY := 2.5                    ## s the way stays free
var _lean := {}
var _free := {}
var _dt := 0.016


func _makes_way(n: int, at: Vector3) -> bool:
	if float(_free.get(n, -1.0)) > _time:
		return true
	var p := Game.player as CharacterBody3D
	if p == null or not is_instance_valid(p):
		return false
	var to := Vector2(at.x - p.global_position.x, at.z - p.global_position.z)
	if to.length() > 1.0 or absf(at.y - p.global_position.y) > 1.5:
		_lean.erase(n)
		return false
	var want := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if want.length() < 0.2:
		return false
	_lean[n] = float(_lean.get(n, 0.0)) + _dt
	if float(_lean[n]) < LEAN:
		return false
	_lean.erase(n)
	_free[n] = _time + WAY
	return true


func _solid_end(n: int) -> void:
	solids = n if _body != null else 0
	if _body != null:
		for k in range(n, PhysicsServer3D.body_get_shape_count(_body.get_rid())):
			PhysicsServer3D.body_set_shape_transform(_body.get_rid(), k, Transform3D(Basis(), Vector3(0.0, -500.0, 0.0)))


## A head against the lens fills the screen: nobody is drawn within LENS_R of the camera.
func _at_lens(at: Vector3) -> bool:
	return _eye != Vector3.INF and Vector2(at.x - _eye.x, at.z - _eye.z).length() < LENS_R and _eye.y - at.y < 2.9


## The very tall long-necked people (archetype 6 of prop_crowd_core.gdshaderinc: seed * 6 from 3.6 to 4) put their antennae through a room's ceiling: indoors they are drawn a fifth smaller.
static func indoor_size(seed_v: float) -> float:
	var g := seed_v * 6.0
	return 0.8 if g >= 3.6 and g < 4.0 else 1.0


func _write(n: int, at: Vector3, yaw: float, size: float, clip: int, was: int, blend: float, ph: float, seed_v: float, amp: float, flags: float) -> void:
	_solid_at(n, at, flags)
	size *= indoor_size(seed_v)
	if _at_lens(at):
		size = 0.0
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at - global_position)
	MB.write_instance(_buf, n, xf, true, Color(float(clip), float(was), blend * blend * (3.0 - 2.0 * blend), ph), true, Color(seed_v, ph * TAU, amp, flags))
