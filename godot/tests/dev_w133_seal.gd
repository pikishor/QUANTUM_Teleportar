extends RefCounted
## w133-fixes probe (not a check): does anything car-like stand or drive inside a building interior while the hero is inside?
## SEAL_MODE=tower (walk-in tower at the spawn, hero in the lobby) or room (a USE door's interior room). SEAL_SECS game seconds sampled.
## Prints every visible MultiMesh instance / VisualInstance3D / Vehicle inside the interior box, by node path.
const TIMEOUT_SECONDS := 140
var host: Node


func run(h: Node) -> void:
	host = h
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Sfx.muted = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 10)
	Game.state = &"play"
	TestMode.god = true
	var p := Game.player as Player
	var mode := OS.get_environment("SEAL_MODE")
	var secs := float(OS.get_environment("SEAL_SECS")) if OS.get_environment("SEAL_SECS") != "" else 20.0
	var box := AABB()
	var skip: Array[Node] = [p]
	if mode == "room":
		var doors: Array = Game.world.doors
		var d: Dictionary = doors[int(OS.get_environment("SEAL_DOOR")) if OS.get_environment("SEAL_DOOR") != "" else 0]
		p.teleport_to(d["pos"])
		await TestLib.frames(host, 20)
		InteriorGameplay.instance.enter(d, true)
		await TestLib.frames(host, 30)
		var it: Interior = InteriorGameplay.instance.interior
		skip.append(it)
		var b: Rect2 = it.bounds
		box = AABB(Vector3(b.position.x, -0.5, b.position.y), Vector3(b.size.x, 6.0, b.size.y))
		if OS.get_environment("SEAL_WIDE") != "":
			box = box.grow(float(OS.get_environment("SEAL_WIDE")))
		print("ROOM %s bounds %s active %s" % [d["type"], b, InteriorGameplay.active])
	else:
		var tf := TowerFloors.instance
		var tw := tf.nearest(Game.SPAWN)
		var lot: CityLayout.Lot = tw["lot"]
		var door := TowerFloors.door_pos(tw, -3.0)
		p.teleport_to(door)
		await TestLib.frames(host, 30)
		skip.append(tf)
		box = AABB(Vector3(lot.rect.position.x, -0.5, lot.rect.position.y), Vector3(lot.rect.size.x, 6.0, lot.rect.size.y))
		print("TOWER lot %d rect %s open %d inside %s" % [lot.index, lot.rect, TowerFloors.open_lot, TowerFloors.inside(p.global_position)])
	Engine.time_scale = 3.0
	if OS.get_environment("SEAL_TIER") != "":
		Game.set_tier_index(int(OS.get_environment("SEAL_TIER")))      # the phone's frame-rate governor changes the tier while he is inside
	var seen := {}
	var end := Time.get_ticks_msec()
	var t := 0.0
	while t < secs:
		await host.get_tree().process_frame
		t += host.get_process_delta_time()
		_scan(host.get_tree().root, box, skip, seen)
		if Game.vehicles != null:
			for v in Game.vehicles.list:
				if is_instance_valid(v) and (v as Node3D).is_visible_in_tree() and (v as Node3D).global_position.distance_to(p.global_position) < 150.0:
					seen["VEHICLE NEAR " + str(v.get("kind"))] = 1
				if is_instance_valid(v) and (v as Node3D).is_visible_in_tree() and box.has_point((v as Node3D).global_position):
					seen["VEHICLE " + str(v.get("kind"))] = int(seen.get("VEHICLE " + str(v.get("kind")), 0)) + 1
	Engine.time_scale = 1.0
	for k in seen:
		print("SEALHIT %s x%d" % [k, seen[k]])
	print("SEALSUM %d kinds in %.0f s (%.1f s real)" % [seen.size(), secs, (Time.get_ticks_msec() - end) / 1000.0])
	Game.state = &"menu"
	main.queue_free()
	await TestLib.frames(host, 2)


func _scan(n: Node, box: AABB, skip: Array[Node], seen: Dictionary) -> void:
	if n in skip:
		return
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is CanvasItem or n is CanvasLayer:
		return
	if n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm != null:
			var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			var xf := mmi.global_transform
			var k := 0
			for i in mini(cnt, 4000):
				var q := xf * mm.get_instance_transform(i).origin
				if box.has_point(q):
					k += 1
			if k > 0:
				var key := "MM " + str(mmi.get_path())
				seen[key] = int(seen.get(key, 0)) + 1
	elif n is VisualInstance3D and not n is Light3D:
		var vi := n as VisualInstance3D
		var ab := vi.global_transform * vi.get_aabb()
		if ab.size.length() < 40.0 and box.intersects(ab):
			var key := "VI " + str(vi.get_path())
			seen[key] = int(seen.get(key, 0)) + 1
	for c in n.get_children():
		_scan(c, box, skip, seen)
