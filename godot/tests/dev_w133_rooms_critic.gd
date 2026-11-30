extends RefCounted
## w133-critic INTERIOR REVIEW PROBE (not a suite test). Real main scene as a phone (touch forced, cards on, 1200x540), REAL fingers: the hero walks into 10 interiors by the stick
## (4 walk-in shops, 3 walk-in towers) or by ENTER (3 USE-door rooms), stays 12 s and swipes the view around. Every frame every car drawn (near / road / parked MultiMesh cars and real
## vehicles, tests/identity_watch_w133.gd samples) is checked: INSIDE the interior's box = a car in the room; in view within 40 m with a clear ray from the lens = a car SEEN from inside.
##   RM_Q=0 RM_SHOTS=<dir> (rendering run) godot --path . res://tests/runner.tscn -- --test=res://tests/dev_w133_rooms_critic.gd --timeout=1500
## Set-up: where the hero stands outside each door. Everything else is a finger.

const TIMEOUT_SECONDS := 1500
const Fingers := preload("res://tests/w116_fingers.gd")
const Watch := preload("res://tests/identity_watch_w133.gd")
var tree: SceneTree
var fg
var w
var p: Player
var shots := ""
var report: Array[String] = []
var n_shot := 0


func _f(n: int) -> void:
	for i in n:
		await tree.process_frame


func _shot(tag: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	n_shot += 1
	tree.root.get_texture().get_image().save_png("%s/%02d_%s.png" % [shots, n_shot, tag])


func run(h: Node) -> void:
	tree = h.get_tree()
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://map.cfg", "user://settings.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	Game.force_touch = true
	TestMode.reset_toggles()
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	h.add_child(main)
	tree.root.size = Vector2i(1200, 540)
	await _f(20)
	Game.state = &"play"
	CrateReveal._quiet = 0
	Game.set_quality(int(OS.get_environment("RM_Q")) if OS.get_environment("RM_Q") != "" else 0)
	await _f(30)
	if Encounters.current != null:
		Encounters.current.enabled = false
	TestMode.god = true
	shots = OS.get_environment("RM_SHOTS")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	p = Game.player as Player
	fg = Fingers.new(h)
	fg.tc.controls_on = true
	w = Watch.new(tree)
	var city := Game.world as City
	if city != null and city.day_night != null:
		city.day_night.frozen = true
		city.day_night.set_hour(13.0)
	# 4 shops, spread over the city
	var sf := ShopFronts.instance
	var picked: Array[Dictionary] = []
	if sf != null:
		var all: Array = sf.all() if sf.has_method(&"all") else sf.shops
		var targets := [Game.SPAWN, Game.SPAWN + Vector3(300, 0, 200), Game.SPAWN + Vector3(-250, 0, -300), Game.SPAWN + Vector3(500, 0, -100)]
		for tg: Vector3 in targets:
			var best: Dictionary = {}
			for s: Dictionary in all:
				if picked.has(s):
					continue
				if best.is_empty() or (s["base"] as Vector3).distance_to(tg) < (best["base"] as Vector3).distance_to(tg):
					best = s
			if not best.is_empty():
				picked.append(best)
	if OS.get_environment("RM_ONLY") == "use":
		picked.clear()
	for s in picked:
		var n: Vector3 = s["n"]
		var door := ShopFronts.at(s, float(s["sd"]), 0.0, 0.0)
		var a := ShopFronts.at(s, float(s["s0"]), 0.3, 0.0)
		var b := ShopFronts.at(s, float(s["s1"]), float(s["d"]), 0.0)
		var box := AABB(Vector3(minf(a.x, b.x), -1.0, minf(a.z, b.z)), Vector3(absf(a.x - b.x), 6.0, absf(a.z - b.z)))
		await _walk_in("shop %s" % s["title"], door + n * 4.0, atan2(n.x, n.z), func() -> bool: return box.has_point(p.global_position + Vector3(0, 0.5, 0)), box)
	# 3 towers
	var tf := TowerFloors.instance
	var used := {}
	if tf != null and OS.get_environment("RM_ONLY") != "use":
		for tg: Vector3 in [Game.SPAWN, Game.SPAWN + Vector3(-300, 0, 250), Game.SPAWN + Vector3(350, 0, 350)]:
			var tw: Dictionary = tf.nearest(tg)
			if tw.is_empty() or used.has(tw["lot"]):
				continue
			used[tw["lot"]] = true
			var n2: Vector3 = tw["n"]
			var lot: CityLayout.Lot = tw["lot"]
			var box2 := AABB(Vector3(lot.cx - lot.w * 0.5, -1.0, lot.cz - lot.d * 0.5), Vector3(lot.w, lot.h, lot.d))
			await _walk_in("tower lot %d" % lot.id if "id" in lot else "tower", TowerFloors.door_pos(tw, 4.0), atan2(n2.x, n2.z), func() -> bool: return TowerFloors.inside(p.global_position), box2)
	# 3 USE-door rooms
	var shop_doors := {}
	if sf != null:
		for s: Dictionary in sf.shops:
			shop_doors[int((s["door"] as Dictionary)["id"]) if s["door"] is Dictionary else int(s["door"])] = true
	var doors: Array = []
	for dd: Dictionary in Game.world.doors:
		if not shop_doors.has(int(dd["id"])):
			doors.append(dd)
	doors.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return (x["pos"] as Vector3).distance_to(Game.SPAWN) < (y["pos"] as Vector3).distance_to(Game.SPAWN))
	var k := 0
	for dd: Dictionary in doors:
		if k >= 3:
			break
		if k > 0 and (dd["pos"] as Vector3).distance_to(doors[0]["pos"]) < 60.0 * k:
			continue
		k += 1
		await _use_room(dd)
	print("W133RM done")
	for r in report:
		print("W133RM ", r)
	fg.up_all()
	TestLib.check(true, "probe ran")


func _watch(tag: String, secs: float, box: AABB) -> Dictionary:
	var inside := {}
	var seen := {}
	var t := 0.0
	var space := (p as Node3D).get_world_3d().direct_space_state
	var k := 0
	while t < secs:
		await _f(1)
		t += 1.0 / 30.0
		k += 1
		if k % 40 == 0:
			fg.look(320.0, 0.0, 6)
		w.cam = Game.camera if is_instance_valid(Game.camera) else tree.root.get_viewport().get_camera_3d()
		if w.cam == null:
			continue
		var cp: Vector3 = w.cam.global_position
		for s: Dictionary in w._car_samples():
			var sp: Vector3 = s["pos"]
			var key := "%s %s at %s" % [s["rep"], s["kind"], str(sp.snapped(Vector3.ONE))]
			if box.grow(0.5).has_point(sp + Vector3(0, 0.6, 0)):
				inside[key] = true
			elif cp.distance_to(sp) < 40.0 and w.cam.is_position_in_frustum(sp + Vector3(0, 0.8, 0)):
				var q := PhysicsRayQueryParameters3D.create(cp, sp + Vector3(0, 0.8, 0))
				q.exclude = [p.get_rid()]
				var hit := space.intersect_ray(q)
				if hit.is_empty() or (hit["position"] as Vector3).distance_to(sp) < 3.0:
					seen[key] = true
		if k == 30 or k == int(secs * 30.0) - 5:
			await _shot(tag.replace(" ", "_"))
	return {"inside": inside.keys(), "seen": seen.keys()}


func _walk_in(tag: String, start: Vector3, yaw: float, is_in: Callable, box: AABB) -> void:
	fg.up_all()
	start.y = TerrainHeight.height_at(start.x, start.z) + 0.4
	for i in 3:
		p.teleport_to(start)
		p.velocity = Vector3.ZERO
		await _f(6)
	p.yaw = yaw
	p.camera_rig.reset_view(yaw, -0.1)
	await _f(60)
	var ok := false
	for i in 240:
		fg.stick(Vector2(0.0, -0.8))
		await _f(1)
		if is_in.call():
			ok = true
			for j in 25:
				await _f(1)
			break
	fg.stick(Vector2.ZERO)
	var r := await _watch(tag, 12.0, box)
	report.append("%s: walked in %s at %s; cars INSIDE %d %s; cars SEEN unblocked %d %s" % [tag, ok, str(p.global_position.snapped(Vector3.ONE)), (r["inside"] as Array).size(),
			str((r["inside"] as Array).slice(0, 6)), (r["seen"] as Array).size(), str((r["seen"] as Array).slice(0, 6))])


func _use_room(d: Dictionary) -> void:
	fg.up_all()
	var dp: Vector3 = d["pos"]
	var dn: Vector3 = d["normal"]
	p.teleport_to(dp + dn * 0.6 + Vector3.UP * 0.3)
	for i in 120:
		await _f(1)
		if fg.button_label(&"interact").begins_with("ENTER") or InteriorGameplay.prompt.begins_with("ENTER"):
			break
	for attempt in 4:
		var fi: int = [6, 0, 6, 2][attempt]
		var hold: int = [3, 2, 12, 1][attempt]
		var at: Vector2 = fg.button(&"interact")
		fg.press(fi, &"interact")
		await _f(hold)
		fg.up(fi)
		for i in 120:
			await _f(1)
			if InteriorGameplay.active:
				break
		report.append("  try %d finger %d hold %d at %s label '%s' -> active %s" % [attempt, fi, hold, str(at), fg.button_label(&"interact"), InteriorGameplay.active])
		if InteriorGameplay.active:
			break
	for i in 240:
		await _f(1)
		if InteriorGameplay.active and not InteriorGameplay.instance.is_fading():
			break
	if not InteriorGameplay.active:
		report.append("  debug: vehicle %s label now '%s' prompt '%s' hero %s state %s" % [p.vehicle, fg.button_label(&"interact"), InteriorGameplay.prompt, str(p.global_position.snapped(Vector3.ONE)), Game.state])
		report.append("USE room %s at %s: not entered (label %s, prompt %s)" % [d.get("type", ""), str(dp.snapped(Vector3.ONE)), fg.button_label(&"interact"), InteriorGameplay.prompt])
		return
	var b: Rect2 = InteriorGameplay.instance.interior.get("bounds")
	var box := AABB(Vector3(b.position.x, -1.0, b.position.y), Vector3(b.size.x, 8.0, b.size.y))
	var r := await _watch("room_%s" % d.get("type", ""), 12.0, box)
	report.append("USE room %s: cars INSIDE %d %s; cars SEEN unblocked %d %s" % [d.get("type", ""), (r["inside"] as Array).size(), str((r["inside"] as Array).slice(0, 6)),
			(r["seen"] as Array).size(), str((r["seen"] as Array).slice(0, 6))])
	InteriorGameplay.instance.force_exit(true)                  # set-up: out for the next door
	await _f(30)
