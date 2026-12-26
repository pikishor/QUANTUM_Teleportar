extends RefCounted
## Look-dev tool: frames of FREE ROAM at 844x390: the title card, a door's chevron, a robbery, a gang fight, a crash, a witness, a seated and a dancing hero. SHOTS=<dir> SHOTS_Q=0|1|2.

const TIMEOUT_SECONDS := 140.0
var host: Node


func frames(n: int) -> void:
	await TestLib.frames(host, n)


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	host.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOTS"), name])
	var s := PerfProbe.snapshot(host.get_viewport())
	printerr("SHOT %s total_d=%d total_p=%d" % [name, s["total_draws"], s["total_prims"]])


func look(at: Vector3, from: Vector3) -> void:
	var p := Game.player as Player
	p.teleport_to(from)
	var d := at - from
	p.yaw = atan2(-d.x, -d.z)
	p.rotation.y = p.yaw
	p.camera_rig.reset_view(p.yaw, -0.16)
	p.camera_rig.snap()


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	Game.force_touch = true
	Game.autostart = false
	DirAccess.make_dir_recursive_absolute(OS.get_environment("SHOTS"))
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://interiors.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	var hud: Hud = null
	for i in 900:
		await frames(10)
		var loading := false
		for n in host.get_tree().root.find_children("*", "", true, false):
			if n is Hud:
				hud = n as Hud
			if n is LoadingOverlay and bool(n.get("visible")):
				loading = true
		if hud != null and not loading and i > 30:
			break
	Game.set_tier_index(int(OS.get_environment("SHOTS_Q")) + 1)
	await frames(60)
	await snap("title")
	hud.press_button(&"freeroam")
	await frames(60)
	var p := Game.player as Player
	p.invuln = 900.0
	var ig := InteriorGameplay.instance
	var door: Dictionary = ig.doors_of(&"bank", p.global_position)[0]
	var n: Vector3 = door["normal"]
	look(door["wall"], Vector3(door["pos"]) + n * 2.6 + n.cross(Vector3.UP) * 3.5 + Vector3(0, 0.3, 0))
	await frames(50)
	await snap("door")
	var sh := StreetHappenings.current
	for kind: StringName in [&"robbery", &"gang", &"crash"]:
		sh.reset()
		(Game.enemies as EnemyManager).clear()
		p.teleport_to(Vector3(Game.SPAWN.x, 0.3, Game.SPAWN.z))
		await frames(10)
		if sh.start(kind, p.global_position):
			var at: Vector3 = sh.event["pos"]
			# from the road beside it: the sidewalk's own road is the open side
			var ox := CityLayout.road_offset(at.x)
			var oz := CityLayout.road_offset(at.z)
			var half := CityLayout.ROAD * 0.5
			var out := Vector3(-signf(ox), 0.0, 0.0) if absf(absf(ox) - half) < absf(absf(oz) - half) else Vector3(0.0, 0.0, -signf(oz))
			look(at, at + out * (15.0 if kind != &"crash" else 9.0) + out.cross(Vector3.UP) * 3.0 + Vector3(0, 0.3, 0))
			await frames(70 if kind != &"gang" else 100)
			var ev := str(sh.event.get("foes", []).map(func(d: Drone) -> String: return "%s/%s aware=%s d=%.0f" % [d.type, d.camp, str(d.aware), d.global_position.distance_to(at)]))
			printerr("EV %s %s victim=%s" % [kind, ev, str(sh.event.get("victim", "none"))])
			await snap(kind)
	sh.reset()
	(Game.enemies as EnemyManager).clear()
	Game.heat = 0.0
	p.teleport_to(Vector3(Game.SPAWN.x, 0.3, Game.SPAWN.z))
	await frames(80)
	Game.add_heat(1.0)
	await frames(4)
	if not sh.witness.is_empty():
		var who: Vector3 = Game.world.ambient.crowd.person_position(int(sh.witness["i"]))
		look(who, who + (p.global_position - who).normalized() * 6.0 + Vector3(0, 0.3, 0))
		await frames(30)
		await snap("witness")
	Game.heat = 0.0
	ig.test_enter(&"bar")
	await frames(30)
	p.invuln = 900.0
	for deed: StringName in [&"sit"]:
		for s: Dictionary in ig.deeds.spots:
			if s["deed"] == deed:
				p.teleport_to(s["pos"])
				await frames(8)
				ig.deeds.perform(s)
				await frames(30)
				await frames(20)
				await snap("sit")
				ig.deeds.perform(s)
				break
	ig.leave(true)
	await frames(4)
	ig.test_enter(&"club")
	await frames(30)
	p.invuln = 900.0
	for s: Dictionary in ig.deeds.spots:
		if s["deed"] == &"dance":
			p.teleport_to(s["pos"])
			await frames(8)
			ig.deeds.perform(s)
			await frames(40)
			await snap("dance")
			break
	TestLib.check(true, "shots")
