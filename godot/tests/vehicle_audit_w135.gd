extends Node3D
## w135-vehicles look audit: every roster kind as a real Vehicle in daylight on an asphalt slab, seen from the front three-quarter at 4 m and 20 m from its body
## (phone aspect: run at 1200x540 or 2400x1080). tools/vehicle_audit_w135.sh /tmp/prefix kinds=sedan,tank q=1 dists=4,20 view=front3q
## Images: <out>_<kind>_<dist>.png

var _args := {}
var _cam: Camera3D
var _kinds: PackedStringArray
var _dists: PackedStringArray
var _ki := 0
var _di := 0
var _wait := 10
var _car: Vehicle
var _near: MultiMeshInstance3D               ## near=kind|hi|lo: the near traffic car of the kind instead of the real Vehicle (same framing)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.lstrip("-").split("=", true, 1)
		if kv.size() > 1:
			_args[kv[0]] = kv[1]
	Game.quality = int(_args.get("q", "1"))
	var ks := String(_args.get("kinds", "all"))
	if ks == "all":
		_kinds = PackedStringArray()
		for k in VehicleSpecs.ROSTER:
			_kinds.append(String(k))
	else:
		_kinds = ks.split(",", false)
	_dists = String(_args.get("dists", "4,20")).split(",", false)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.58, 0.7, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.65, 0.75)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-45.0, 35.0, 0.0)
	sun.light_cull_mask = 0xFFFFF
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400.0, 400.0)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.21)
	fm.roughness = 0.85
	fl.material_override = fm
	add_child(fl)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.far = 900.0
	add_child(_cam)
	_cam.make_current()
	Engine.max_fps = 30
	_next_car()


func _next_car() -> void:
	if is_instance_valid(_near):
		_near.queue_free()
	if _args.has("near"):
		_make_near()
	if is_instance_valid(_car):
		_car.deactivate()
		_car.queue_free()
	_car = Vehicle.new()
	add_child(_car)
	_car.setup(StringName(_kinds[_ki]), null)
	var y := 0.0
	_car.activate(Vector3(0.0, y, 0.0), 0.0)
	_car.set_physics_process(false)
	_car.visual.set_lights(0.0, 0.3, 1.0)
	if is_instance_valid(_near):
		_car.visible = false


func _make_near() -> void:
	var k := NearTraffic.KINDS.find(StringName(_kinds[_ki]))
	if k < 0:
		return
	var mode := String(_args["near"])
	var blank := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	blank.fill(Color(0, 0, 0, 1))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var sh := "res://assets/shaders/prop_nearcar_hi.gdshader"
	if mode == "kind":
		mm.mesh = NearTraffic.kind_meshes()[k]
		sh = "res://assets/shaders/prop_nearcar_kind.gdshader"
	elif mode == "lo":
		mm.mesh = NearTraffic.car_mesh()
		sh = "res://assets/shaders/prop_nearcar.gdshader"
	else:
		mm.mesh = NearTraffic.car_mesh_hi()
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, 0.0), Vector3.ZERO))
	mm.set_instance_custom_data(0, Color(float(int(_args.get("paint", "1"))), float(k), 0.0, 0.0))
	var mat := ShaderMaterial.new()
	mat.shader = load(sh) as Shader
	mat.set_shader_parameter(&"light_map", ImageTexture.create_from_image(blank))
	mat.set_shader_parameter(&"w147", 0.0 if OS.get_environment("W147_OLD") == "1" else 1.0)
	_near = MultiMeshInstance3D.new()
	_near.multimesh = mm
	_near.material_override = mat
	_near.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 10, 40))
	add_child(_near)


func _process(_dt: float) -> void:
	if is_instance_valid(_near) and is_instance_valid(_car):                # w147: the real car shows itself again after activate(): only the near car is judged here
		_car.visible = false
		if _car.visual != null and is_instance_valid(_car.visual.model):
			_car.visual.model.visible = false
	if _wait > 0:
		_wait -= 1
		return
	var ln: float = float(_car.spec.get("len", 4.6))
	var wd: float = float(_car.spec.get("wid", 2.0))
	var hg: float = float(_car.spec.get("hgt", 1.5))
	var aabb := AABB()
	var first := true
	for mi: MeshInstance3D in _car.find_children("Body*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var bb := mi.global_transform * mi.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	if not first and not _car.spec.has("len"):
		ln = maxf(aabb.size.z, aabb.size.x)
		hg = aabb.size.y
	var dist := float(_dists[_di])
	var c := Vector3(0.0, hg * 0.5, 0.0)
	if not first:
		c.y = aabb.get_center().y
	var r := ln * 0.5 + dist
	var dir := Vector3(-0.62, 0.0, -0.78).normalized()
	if String(_args.get("view", "front3q")) == "rear3q":
		dir = Vector3(-0.62, 0.0, 0.78).normalized()
	if String(_args.get("view", "front3q")) == "side":
		dir = Vector3(-1.0, 0.0, 0.0)
	var pos := c + dir * r
	pos.y = maxf(1.6, c.y + hg * 0.25 + dist * 0.12)
	_cam.global_position = pos
	_cam.look_at(c, Vector3.UP)
	_car.update_lod(pos.distance_to(_car.global_position))
	_cam.fov = clampf(2.0 * rad_to_deg(atan((ln * 0.62 + 0.4) / maxf(r, 0.1))), 22.0, 70.0) if dist >= 10.0 else 58.0
	_wait -= 1
	if _wait > -5:
		return
	get_viewport().get_texture().get_image().save_png("%s_%s_%02d.png" % [_args.get("out", "/tmp/va"), _kinds[_ki], int(dist)])
	_wait = 2
	_di += 1
	if _di >= _dists.size():
		_di = 0
		_ki += 1
		if _ki >= _kinds.size():
			print("AUDIT DONE")
			get_tree().quit()
			return
		_next_car()
		_wait = 6
