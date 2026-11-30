extends RefCounted
## w133-fixes probe (not a check): a vehicle driven at full throttle straight at a walk-in shop's door / glass and at a walk-in tower's street door. Does it end inside the room?
## RAM_KIND (sedan / bike ...), RAM_AIM (door / glass), RAM_WHAT (shop / tower).
const TIMEOUT_SECONDS := 140
var host: Node


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await TestLib.frames(host, 10)
	Game.state = &"play"
	TestMode.god = true
	var p := Game.player as Player
	var vm := Game.vehicles as VehicleManager
	var kind := StringName(OS.get_environment("RAM_KIND")) if OS.get_environment("RAM_KIND") != "" else &"sedan"
	var what := OS.get_environment("RAM_WHAT") if OS.get_environment("RAM_WHAT") != "" else "shop"
	var aim_glass := OS.get_environment("RAM_AIM") == "glass"
	var n := Vector3.ZERO
	var target := Vector3.ZERO
	var inside := Callable()
	if what == "shop":
		var sf := ShopFronts.instance
		await TestLib.frames(host, 2)
		var s: Dictionary = sf.shops[int(OS.get_environment("RAM_I")) if OS.get_environment("RAM_I") != "" else 0]
		n = s["n"]
		var sv := float(s["sd"]) + (2.5 if aim_glass else 0.0)
		target = ShopFronts.at(s, sv, 0.0, 0.0)
		p.teleport_to(ShopFronts.at(s, float(s["sd"]), 2.0, 0.3))
		await TestLib.frames(host, 30)
		print("RAM shop %s open %s door %s" % [s["kind"], not sf.current().is_empty(), target])
		inside = func(q: Vector3) -> bool:
			var a := ShopFronts.at(s, float(s["s0"]), 0.3, 0.0)
			var b := ShopFronts.at(s, float(s["s1"]), float(s["d"]), 0.0)
			return q.x > minf(a.x, b.x) and q.x < maxf(a.x, b.x) and q.z > minf(a.z, b.z) and q.z < maxf(a.z, b.z)
	else:
		var tf := TowerFloors.instance
		var tw := tf.nearest(Game.SPAWN)
		n = tw["n"]
		target = TowerFloors.door_pos(tw, 0.0)
		p.teleport_to(TowerFloors.door_pos(tw, -3.0))
		await TestLib.frames(host, 30)
		print("RAM tower open %d door %s" % [TowerFloors.open_lot, target])
		inside = func(q: Vector3) -> bool: return TowerFloors.inside(q)
	var start := target + n * 14.0
	var v := vm.spawn_parked(kind, Vector3(start.x, 0.3, start.z), atan2(n.x, n.z))
	await TestLib.frames(host, 5)
	vm.enter(v)
	await TestLib.frames(host, 20)
	print("RAM driving %s from %s heading to %s (in car %s)" % [kind, v.global_position, target, p.vehicle == v])
	var worst := false
	Input.action_press(&"move_forward")
	for i in 240:
		await host.get_tree().physics_frame
		if inside.call(v.global_position):
			worst = true
	Input.action_release(&"move_forward")
	print("RAMRESULT %s %s %s: car at %s inside %s (ever %s), hero inside %s" % [what, kind, "glass" if aim_glass else "door", v.global_position, inside.call(v.global_position), worst, inside.call(p.global_position)])
	Game.state = &"menu"
	main.queue_free()
	await TestLib.frames(host, 2)
