extends RefCounted
## WAVE 150 ROOMS (owner: "going in a building I still see just a box"). The real main scene at 844x390 with the phone HUD. All of these fail on the wave 149 code:
##   back      every city USE room has a toilet behind it, and rooms have angled corners
##   textures  the room shaders have the real surface textures with normal maps bound
##   tower     a walk-in tower floor has a toilet with a bowl, doors that are drawn and swing when the hero comes near, soft contact shadows
##   break     a shot at a ceiling lamp puts it out; a shot at a screen breaks it
##   hud       indoors the QUANTUM CORES line is off the screen
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	L.fast(true)
	# --- USE rooms (data and node)
	var toilets := 0
	var cut := 0
	var city_types: Array[StringName] = [&"bank", &"police", &"arcade", &"bodega", &"bar"]
	for t in city_types:
		var plan := InteriorGen.plan_for(t, 7)
		for r: Dictionary in plan.rooms:
			if r["role"] == "toilet":
				toilets += 1
		cut += (plan.get("chamfers") as Array).size() if plan.get("chamfers") != null else 0
	TestLib.check(toilets >= 4, "USE rooms have a toilet behind them (%d of 5)" % toilets)
	TestLib.check(cut >= 5, "USE rooms have angled corners (%d)" % cut)
	var it: Node3D = InteriorGen.build(&"bank", 7, Vector3(900, 600, 900), 1)
	h.add_child(it)
	var mat: ShaderMaterial = it.call(&"actor_material")
	TestLib.check(mat.get_shader_parameter(&"rt_nor") != null and mat.get_shader_parameter(&"rt_alb") != null, "room surfaces have real textures and normal maps bound")
	var kept: Variant = mat.get_shader_parameter(&"kept")
	var joins := InteriorArch.joinery(it.get("plan"))
	TestLib.check(kept != null and float(kept) == 1.0 and joins.get_luminance() > 0.45 and joins.s < 0.3, "a bank is a clean, lit place with stone mouldings, not brass lines on dirty concrete (%s)" % joins)
	var doors := it.find_children("*", "RoomDoor", false, false)
	TestLib.check(doors.size() >= 2, "the doorways inside have doors (%d)" % doors.size())
	it.queue_free()
	await L.f(2)
	# --- a walk-in tower
	var tf := TowerFloors.instance
	tf.towers.clear()
	tf._collect()
	var tw := tf.nearest(Game.SPAWN, TowerFloors.MIN_H, &"office")
	await L.tp(TowerFloors.door_pos(tw, 3.0), 0.0)
	tf.open(tw)
	await L.tp(TowerFloors.door_pos(tw, -2.5), 0.0)
	await L.secs(1.0)
	var bowl := {}
	var screen: Array = []
	var door_box: Array = []
	var idx := 0
	for b: Array in tf._room_boxes(0):
		if b[9] == &"toilet":
			bowl = {"b": b}
		if b[9] == &"door":
			door_box = b
	TestLib.check(not bowl.is_empty() and not door_box.is_empty(), "the street floor has a toilet behind a door")
	var tdoors := tf.find_children("*", "RoomDoor", false, false)
	TestLib.check(tdoors.size() >= 2, "the floor's doorways have doors (%d)" % tdoors.size())
	if not tdoors.is_empty():
		var d: Node3D = tdoors[0]
		await L.tp(d.to_global(Vector3(0.6, 0.0, 1.2)), 0.0)
		await L.secs(1.0)
		TestLib.check(absf(float(d.get("swing"))) > 1.0, "a door opens as the hero comes up to it (%.2f rad)" % float(d.get("swing")))
	var mesh := tf.get_node_or_null(^"TowerMesh")
	TestLib.check(mesh != null and mesh.get_node_or_null(^"TowerShadows") != null, "furniture stands on soft contact shadows")
	var lv := tf._levels
	var lamp := TowerFloors.at(tw, 8.0, TowerFloors.SHAFT_W + 2.0, lv[1] - TowerFloors.SLAB - 0.05)
	await L.tp(TowerFloors.door_pos(tw, -2.5), 0.0)
	await L.secs(0.5)
	var hit: bool = tf.has_method(&"damage_at") and tf.call(&"damage_at", lamp)
	TestLib.check(hit and (tf.get("_dead") as PackedVector3Array).size() == 1, "a shot at a ceiling lamp puts it out")
	for b: Array in tf._room_boxes(0):
		idx += 1
		if b[9] == &"screen" and screen.is_empty():
			screen = b
	var sp := TowerFloors.at(tw, (screen[0] + screen[3]) * 0.5, (screen[1] + screen[4]) * 0.5, (screen[2] + screen[5]) * 0.5)
	var smashed: bool = tf.has_method(&"damage_at") and tf.call(&"damage_at", sp)
	TestLib.check(smashed, "a shot at a screen breaks it")
	var hud := L.host.get_tree().get_first_node_in_group(&"hud") as Hud
	TestLib.check(hud != null and hud.cores_line_hidden(), "indoors the QUANTUM CORES line is off the screen")
	tf.close()
	await L.finish()
