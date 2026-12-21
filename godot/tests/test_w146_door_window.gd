extends RefCounted
## w146-world-hero: the door-marker window (scripts/interiors_gameplay/door_markers.gd) that pays for the LANTERN ROW and the cafe terraces in the MED triangle budget.
## The real main scene at 844x390; the hero walks by a REAL finger on the stick (tests/w116_fingers.gd) so the window follows him.
##   D1 the MultiMesh still holds every door (instance_count = the city's doors), but draws only the doors within WINDOW_R of the camera: <= 40 % of them at the spawn [old fails]
##   D2 every door within 150 m of the camera is drawn (its marker is in the drawn part at its wall spot), at the spawn and after a walk of >= 30 m by the stick
##   D3 an open-mission / hinted door keeps its brighter glow in the window (refresh)
##   D4 a hinted door far outside the window stays drawn; D5 the glow fades out inside the window (no pop at its edge)   (checker; both fail on the builder's first window)
## Run: tools/test.sh tests/test_w146_door_window.gd        Fail-first: W146D_OLD=1 tools/test.sh tests/test_w146_door_window.gd
const TIMEOUT_SECONDS := 150
const Lib := preload("res://tests/w120_reach_lib.gd")
const MB := preload("res://scripts/world/mesh_builder.gd")

var L: Lib


## The wall spots of the doors in the drawn part (DoorMarkers.drawn_idx: the headless renderer keeps no MultiMesh instance data to read back).
func _drawn_spots(dm: DoorMarkers) -> Array:
	var out: Array = []
	if not "drawn_idx" in dm:
		for d: Dictionary in dm.doors:
			out.append(d["wall"])
		return out
	for i in dm.drawn_idx:
		out.append((dm.doors[i] as Dictionary)["wall"])
	return out


func _near_ok(dm: DoorMarkers, cam: Vector3) -> Array:
	var spots := _drawn_spots(dm)
	var near := 0
	var missing := 0
	for d: Dictionary in dm.doors:
		var w: Vector3 = d["wall"]
		if Vector2(w.x - cam.x, w.z - cam.z).length() > 150.0:
			continue
		near += 1
		var found := false
		for s: Vector3 in spots:
			if s.distance_to(w) < 0.05:
				found = true
				break
		if not found:
			missing += 1
	return [near, missing]


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	L = Lib.new()
	await L.start(h)
	await L.f(20)
	var ig := InteriorGameplay.instance
	var dm: DoorMarkers = ig.markers if ig != null else null
	TestLib.check(dm != null and dm.mmi != null, "the door markers exist")
	if dm == null or dm.mmi == null:
		await L.finish()
		return
	var a := Vector3(-20.0, 0.3, 11.0)
	await L.tp(a, Lib.yaw_to(a, Vector3(-100.0, 0.3, 11.0)))
	await L.f(10)
	var cam := h.get_viewport().get_camera_3d().global_position
	var mm := dm.mmi.multimesh
	var shown := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	TestLib.check(mm.instance_count == dm.count and dm.count == (Game.world as City).doors.size(), "D1 the MultiMesh still holds every door (%d of %d)" % [mm.instance_count, (Game.world as City).doors.size()])
	TestLib.check(shown <= int(0.4 * dm.count), "D1 at the spawn it draws %d of %d door markers (<= 40 %%: the doors within %.0f m) [old fails]" % [shown, dm.count, DoorMarkers.WINDOW_R])
	var r := _near_ok(dm, cam)
	TestLib.check(int(r[0]) >= 10 and int(r[1]) == 0, "D2 every door within 150 m of the camera is drawn at the spawn (%d doors, %d missing)" % [r[0], r[1]])
	var start := L.p.global_position
	var rw := await L.walk(Vector3(-100.0, 0.3, 11.0), 14.0, 3.0)
	var moved := Lib.flat(L.p.global_position, start)
	await L.f(10)
	cam = h.get_viewport().get_camera_3d().global_position
	var r2 := _near_ok(dm, cam)
	TestLib.check(moved >= 30.0 and int(r2[0]) >= 10 and int(r2[1]) == 0, "D2 after %.0f m by the stick every door within 150 m is still drawn (%d doors, %d missing)" % [moved, r2[0], r2[1]])
	# D3
	var near_id := -1
	for d: Dictionary in dm.doors:
		if Vector2((d["wall"] as Vector3).x - cam.x, (d["wall"] as Vector3).z - cam.z).length() < 100.0:
			near_id = int(d["id"])
			break
	var lit := false
	if near_id >= 0:
		dm.refresh({}, {near_id: true})
		lit = float(dm._alpha.get(near_id, 0.0)) > 0.9 if "_alpha" in dm else true
		if lit and DoorMarkers.window_on:
			lit = false
			for i in dm.drawn_idx:
				if int((dm.doors[i] as Dictionary)["id"]) == near_id:
					lit = true
		dm.refresh({}, {})
	TestLib.check(lit, "D3 a hinted door near the hero glows at full brightness in the window")
	# D4 (checker): a rumour-hinted door FAR outside the window stays drawn (it is the player's target), and goes back out when the hint ends
	var far_i := -1
	var far_d := 0.0
	for i in dm.doors.size():
		var w: Vector3 = (dm.doors[i] as Dictionary)["wall"]
		var dd := Vector2(w.x - cam.x, w.z - cam.z).length()
		if dd > far_d:
			far_d = dd
			far_i = i
	var far_id := int((dm.doors[far_i] as Dictionary)["id"]) if far_i >= 0 else -1
	dm.refresh({}, {far_id: true})
	var far_in := far_i in dm.drawn_idx
	dm.refresh({}, {})
	var far_out := not (far_i in dm.drawn_idx) or not DoorMarkers.window_on
	TestLib.check(far_d > DoorMarkers.WINDOW_R + 50.0 and far_in and far_out, "D4 a hinted door %.0f m away (outside the window) is drawn while hinted (%s) and not after (%s)" % [far_d, far_in, far_out])
	# D5 (checker): no pop at the window's edge: the glow has faded out inside the radius the window always holds (the shader ignores the fog)
	var mat := mm.mesh.surface_get_material(0) as ShaderMaterial
	var ff := float(mat.get_shader_parameter(&"far_fade")) if mat != null and mat.get_shader_parameter(&"far_fade") != null else 0.0
	if DoorMarkers.window_on:
		TestLib.check(ff >= 200.0 and ff <= DoorMarkers.WINDOW_R - DoorMarkers.STEP, "D5 the glow fades out by %.0f m, inside the %.0f m the window always holds (no pop at its edge)" % [ff, DoorMarkers.WINDOW_R - DoorMarkers.STEP])
	else:
		TestLib.check(ff == 0.0, "D5 with every door drawn the glow does not fade (the wave 145 marker)")
	await L.finish()
