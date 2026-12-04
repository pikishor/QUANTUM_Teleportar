extends RefCounted
## WAVE 136 (w136-leftovers, wave 135 "found, not fixed"): the rover and the hover skiff, the two main roster cars the critic graded C / C+ (chunky kit boxes). Each now has its
## own Blender remodel (tools/blender/model_car_rover_w136.py, model_car_skiff_w136.py: lofted / revolved parts, glass, a real wheel or fan set, Body + Body_LOD1).
## The real main scene as a phone (touch forced, cards on, 1200x540, MED), REAL fingers (tests/w116_fingers.gd):
##   DETAIL     the game builds each kind (Vehicle.setup) from the w136 model: near model >= BAR_TRIS triangles, >= 4 surfaces, a Body_LOD1 (far mesh of the SAME model)
##            and the paint samples its own atlas by the model's UVs (CraftLookW135 tiled every textured surface triplanar: the atlas islands smeared as rings)
##   FAR        60 m away the far body of that same model is drawn (Body_LOD1 shown, the model name unchanged): one model far, near and driven
##   BY FINGER  the stick walks the hero to the parked car, ENTER by a finger: he sits in it; GAS by a finger drives it and the body mesh and model do not change
## Run: tools/test.sh tests/test_vehicle_look_w136.gd     Old code: W136V_OLD=1 tools/test.sh tests/test_vehicle_look_w136.gd (fails)

const TIMEOUT_SECONDS := 160
const KINDS: Array[StringName] = [&"rover", &"skiff"]
const BAR_TRIS := 7500
const Fingers := preload("res://tests/w116_fingers.gd")
const W135 := preload("res://tests/test_enemy_look_w135.gd")
var host: Node
var fg: Fingers


func _secs(s: float, act := Callable()) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await host.get_tree().process_frame
		if act.is_valid():
			act.call(float(Time.get_ticks_msec() - t0) / 1000.0)


func run(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://roam.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	CrateReveal._quiet = 0
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	host.get_tree().root.size = Vector2i(1200, 540)
	await TestLib.frames(host, 20)
	Game.state = &"play"
	Game.set_quality(1)
	await TestLib.frames(host, 20)
	if Encounters.current != null:
		Encounters.current.enabled = false
	fg = Fingers.new(host)
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	TestLib.check(p != null and vm != null and fg.tc != null, "the main scene has the hero, the vehicles and the touch controls")
	if p == null or vm == null:
		return
	print("W136 vehicles: ", "OLD (W136V_OLD=1)" if not VehicleSpecs.w136_on else "wave 136 models")
	if NearTraffic.instance != null:
		NearTraffic.instance.enabled = false
		NearTraffic.instance.reset()
	if RoadTraffic.instance != null:
		RoadTraffic.instance.enabled = false
	var home := p.global_position
	var view := Vector3(p.yaw, p.camera_rig.yaw, p.camera_rig.pitch)    # the view of the first kind: every kind is parked straight ahead of it (a clear street)
	for kind in KINDS:
		await _one(kind, p, vm, home, view)
	fg.up_all()


func _one(kind: StringName, p: Player, vm: VehicleManager, home: Vector3, view: Vector3) -> void:
	# set-up: no other real car in reach (ENTER takes the nearest), the hero back at the start, the car 7 m straight ahead of the camera
	for c in vm.list.duplicate():
		if is_instance_valid(c) and c.active and c != p.get(&"vehicle"):
			vm._release(c)                                                # set-up only: frees the slot (the cap is full of parked cars at the start)
	p.teleport_to(home + Vector3(0.0, 0.5, 0.0))
	# set-up: the same view for every kind. The camera kept the heading of the last drive, so the next car was parked wherever that drive left it facing: the skiff once sat 7 m
	# in front of a kerb pickup and GAS drove it 0.9 m into that pickup (CI, wave 137); on the wave 136 code the same drift sent the hero walking off past the skiff.
	p.yaw = view.x
	p.camera_rig.yaw = view.y
	p.camera_rig.pitch = view.z
	p.camera_rig.snap()
	await _secs(0.6)
	var cam := Game.camera
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var at := p.global_position + fwd * 7.0
	at.y = home.y
	for c in vm.list.duplicate():
		if is_instance_valid(c) and c.active and c != p.get(&"vehicle"):
			vm._release(c)
	var car := vm.spawn_parked(kind, at, atan2(fwd.x, fwd.z) + PI * 0.5)
	TestLib.check(car != null, "%s: the vehicle manager parks one" % kind)
	if car == null:
		return
	await _secs(0.4)
	var vis := car.visual
	var want := String(VehicleSpecs.W136_MODEL[kind])
	var tris := 0                                                       # the near model: body (glass split off), wheels / fans; not the far body
	var surf := 0
	for n in vis.model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != vis.body_lod1 and mi.visible and mi.mesh != null:
			tris += W135.tris(mi.mesh)
			surf += mi.mesh.get_surface_count()
	print("W136 %-6s model %s body %d tris, %d surfaces, LOD1 %s" % [kind, vis.model_name, tris, surf, vis.body_lod1 != null])
	TestLib.check(vis.model_name == want, "%s: built from its wave 136 remodel %s (got %s)" % [kind, want, vis.model_name])
	TestLib.check(tris >= BAR_TRIS and surf >= 4, "%s: the near model has %d triangles >= %d and %d surfaces >= 4" % [kind, tris, BAR_TRIS, surf])
	TestLib.check(vis.body_lod1 != null, "%s: the same model carries its far body (Body_LOD1)" % kind)
	var bm := vis.get(&"_body_mat") as BaseMaterial3D
	var own_uv: bool = bm != null and bm.albedo_texture != null and bm.albedo_texture.resource_path.contains(want) and not bm.uv1_triplanar
	TestLib.check(own_uv, "%s: the paint samples its own baked atlas by the model's UVs (not tiled triplanar over the hull: %s)" % [kind, "triplanar" if bm != null and bm.uv1_triplanar else "ok" if own_uv else "no atlas"])
	# FAR: the hero 60 m away, the far body of that model drawn
	var body0: Mesh = vis.body.mesh if vis.body != null else null
	p.teleport_to(car.global_position - fwd * 60.0 + Vector3(0.0, 0.5, 0.0))
	await _secs(0.8)
	var far_ok: bool = vis.body_lod1 != null and vis.body_lod1.visible and vis.model_name == want
	TestLib.check(far_ok, "%s: 60 m away the far body of the same model is drawn (%s)" % [kind, "LOD1 shown" if far_ok else "no LOD1 of this model"])
	# BY FINGER: back 7 m behind it, the stick walks him up, ENTER, GAS
	p.teleport_to(car.global_position - fwd * 7.0 + Vector3(0.0, 0.5, 0.0))
	await _secs(0.6)
	await _secs(5.0, func(_t: float) -> void:
		var d := Vector2(p.global_position.x - car.global_position.x, p.global_position.z - car.global_position.z).length()
		fg.stick(Vector2(0.0, -1.0) if d > 2.6 else Vector2.ZERO))
	fg.stick(Vector2.ZERO)
	await _secs(0.3)
	var used := fg.press(4, &"interact")
	await _secs(0.25)
	fg.up(4)
	await _secs(0.9)
	var drv := p.get(&"vehicle") as Vehicle
	TestLib.check(used and drv == car, "%s: the stick walks him up and ENTER by a finger puts him in it (%s)" % [kind, drv.kind if drv != null else "none"])
	if drv != car:
		return
	var start := car.global_position
	fg.press(5, &"move_forward")
	await _secs(4.0)                                                    # a hover skiff spools up before it pulls
	fg.up(5)
	await _secs(0.3)
	var moved := car.global_position.distance_to(start)
	TestLib.check(moved > 3.0 and vis.body != null and vis.body.mesh == body0 and vis.model_name == want,
			"%s: GAS by a finger drives it %.1f m and its model stays %s" % [kind, moved, vis.model_name])
	# out again (ENTER) for the next kind
	fg.press(4, &"interact")
	await _secs(0.25)
	fg.up(4)
	await _secs(0.9)
