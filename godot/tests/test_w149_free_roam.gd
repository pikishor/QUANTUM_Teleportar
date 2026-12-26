extends RefCounted
## w149-freedom: FREE ROAM. The title card pressed by a REAL finger, no story step or nag, the story kept for CONTINUE, the street's own happenings (robbery, gang fight, chase,
## crash), a witness who films and calls the Authority, and every activity open. Fails with W149H_OLD=1 and on the wave 148 code (no FREE ROAM card).

const TIMEOUT_SECONDS := 140.0
var host: Node
var hud: Hud


func frames(n: int) -> void:
	await TestLib.frames(host, n)


func finger(id: StringName) -> bool:
	hud._layout_key = ""
	hud._ensure_layout()
	for b: Dictionary in hud.buttons:
		if b["id"] == id:
			var at: Vector2 = host.get_tree().root.get_final_transform() * (b["rect"] as Rect2).get_center()
			for down in [true, false]:
				var e := InputEventScreenTouch.new()
				e.index = 3
				e.position = at
				e.pressed = down
				Input.parse_input_event(e)
				await frames(3)
			return true
	return false


## Frames until the happening is over (at most 90: a fast machine's frames are shorter than a slow one's).
func over(sh: StreetHappenings) -> void:
	for k in 90:
		await frames(1)
		if sh.event.is_empty():
			return


func run(h: Node) -> void:
	host = h
	Sfx.muted = true
	Game.force_touch = true
	Game.autostart = false
	for f in ["user://progress.cfg", "user://save.cfg", "user://save.cfg.bak", "user://save.cfg.old", "user://map.cfg", "user://interiors.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var win := h.get_window()
	win.size = Vector2i(844, 390)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	host.add_child(main)
	await frames(40)
	hud = host.get_tree().root.find_child("Hud", true, false) as Hud
	var prog := Game.progress as Progress
	TestLib.check(await finger(&"freeroam"), "the title has a FREE ROAM card beside the story")
	await frames(30)
	TestLib.check(Game.state == &"play" and FreeRoam.on, "a finger on it starts free roam (%s)" % Game.state)
	var camp: Object = FreeRoam.campaign()
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	for i in 40:
		await frames(20)
	TestLib.check(camp != null and camp.state == &"idle" and camp.hud_line() == "", "after a minute no story step has started by itself (%s)" % (camp.state if camp != null else "none"))
	TestLib.check(not hud.campaign_owns_goal() and hud.objective_text() == "FREE ROAM", "no objective nags (%s)" % hud.objective_text())
	TestLib.check(MenuFlags.offered(&"side_open") and MenuFlags.offered(&"sh_open") and not MenuFlags.show_cut() and HeistScripts.unlocked(HeistScripts.IDS[-1], 0), "side jobs, heists and safehouses are open")
	var sh := StreetHappenings.current
	TestLib.check(sh != null and sh.started >= 1, "the streets started something by themselves (%d; next in %.1f, job %s, state %s, inside %s, active %s)" % [sh.started if sh != null else 0, sh.next_in if sh != null else -1.0, str(StreetHappenings.job_running()), Game.state, str(InteriorGameplay.active), str(sh.active() if sh != null else false)])
	if sh == null:
		return
	var p := Game.player as Player
	p.invuln = 600.0
	var em := Game.enemies as EnemyManager
	# join: stop a robbery
	sh.reset()
	em.clear()
	TestLib.check(sh.start(&"robbery", p.global_position) and sh.markers().size() == 1, "a robbery starts and is on the radar")
	var at: Vector3 = sh.event.get("pos", p.global_position)
	# w149 checker: it reads as a robbery from across the street: gangsters on foot with their guns on somebody who cowers (two spiked swarm drones before, which blew up)
	var men: Array = sh.event.get("foes", [])
	var was: Array = men.map(func(d: Drone) -> Vector3: return d.global_position)
	await frames(240)
	var still := not men.is_empty()
	for k in men.size():
		var d: Drone = men[k]
		var to: Vector3 = at - d.global_position
		still = still and d is Operative and d.camp == Factions.GANG and d.active and not d.dead and not d.aware and d.global_position.distance_to(was[k]) < 1.5 and absf(angle_difference(d.yaw, atan2(-to.x, -to.z))) < 0.5
	TestLib.check(still and not sh.event.is_empty(), "two gangsters stand over the spot with their guns on it until somebody comes (%s) [striker drones before]" % str(men.map(func(d: Drone) -> String: return "%s %s aware %s" % [d.type, d.camp, str(d.aware)])))
	var vic := sh._victim_index(sh.event)
	TestLib.check(vic >= 0 and bool(Game.world.ambient.crowd.is_cowering(vic)) and Game.world.ambient.crowd.person_position(vic).distance_to(at) < 1.0, "somebody cowers between them (%d, chosen %s)" % [vic, str(sh.event.get("victim", {}))])
	p.teleport_to(at + Vector3(3.0, 0.3, 3.0))             # beside it: a spot 14 m off can be inside a building, and the city puts him out on a far street
	await frames(2)
	var cr := prog.credits
	for d in (sh.event.get("foes", []) as Array).duplicate():
		d.damage(100000.0)
	await frames(30)
	TestLib.check(sh.event.is_empty() and sh.won == 1 and prog.credits >= cr + StreetHappenings.PAY[&"robbery"], "stopping it pays (%d -> %d CR)" % [cr, prog.credits])
	# men who fall with the hero nowhere near pay nothing
	sh.reset()
	em.clear()
	if sh.start(&"robbery", p.global_position):
		p.teleport_to(Vector3(sh.event["pos"]) + Vector3(0, 0.3, 120.0))
		var cr2 := prog.credits
		var won0 := sh.won
		for d in (sh.event.get("foes", []) as Array).duplicate():
			d.damage(100000.0)
		await frames(30)
		TestLib.check(sh.event.is_empty() and sh.won == won0 and prog.credits - cr2 < StreetHappenings.PAY[&"robbery"], "men who fall with the hero far away pay nothing (event %s, won %d -> %d, cr %d -> %d, state %s)" % [str(sh.event.get("kind", "none")), won0, sh.won, cr2, prog.credits, Game.state])
		p.teleport_to(at + Vector3(3.0, 0.3, 3.0))
		await frames(2)
	# ignore: it ends by itself
	em.clear()
	Game.heat = 0.0
	TestLib.check(sh.start(&"gang", p.global_position), "a gang fight starts")
	var hp0 := 0.0
	for d in sh.event.get("foes", []):
		hp0 += d.hp
	p.teleport_to(Vector3(sh.event["pos"]) + Vector3(0, 0.3, 45.0))
	await frames(400)
	var hp1 := 0.0
	for d in sh.event.get("foes", []):
		hp1 += d.hp
	TestLib.check(hp1 < hp0, "the gangs shoot each other (%.0f -> %.0f hp)" % [hp0, hp1])
	sh.event["ttl"] = 0.1
	await over(sh)
	TestLib.check(sh.event.is_empty() and sh.ignored >= 1, "left alone it ends (state %s, ttl %.1f, hero %s, %.0f m, foes %s)" % [Game.state, float(sh.event.get("ttl", 0.0)), str(sh.event.get("hero", false)), p.global_position.distance_to(sh.event.get("pos", p.global_position)), str(sh.event.get("foes", []).map(func(d: Drone) -> bool: return d.aware))])
	em.clear()
	Game.heat = 0.0
	TestLib.check(sh.start(&"chase", p.global_position), "a car chase starts")
	for k in 4:                                    # (a runner may wreck himself in the traffic, far from the hero, before the hero gets to him: that chase is over and pays nothing; the next one)
		if sh.event.is_empty():
			sh.reset()
			if not sh.start(&"chase", p.global_position):
				break
		var r0: Vehicle = sh.event["cars"][0]
		var f0 := r0.global_position
		await frames(120)
		if not sh.event.is_empty():
			TestLib.check(r0.global_position.distance_to(f0) > 8.0, "the runner drives (%.0f m)" % r0.global_position.distance_to(f0))
			break
	if not sh.event.is_empty():
		var runner: Vehicle = sh.event["cars"][0]
		p.teleport_to(runner.global_position + Vector3(2.5, 0.3, 2.5))
		runner.damage(runner.max_hp * 0.8 / VehicleSpecs.EXTERNAL_DAMAGE)
		await over(sh)
		TestLib.check(sh.event.is_empty() and sh.won == 2, "wrecking the runner ends the chase (event %s, state %s, won %d, hp %.0f of %.0f, %.0f m)" % [str(sh.event.get("kind", "over")), Game.state, sh.won, runner.hp if is_instance_valid(runner) else -1.0, runner.max_hp if is_instance_valid(runner) else -1.0, p.global_position.distance_to(runner.global_position) if is_instance_valid(runner) else -1.0])
	p.teleport_to(Vector3(Game.SPAWN.x, 0.3, Game.SPAWN.z))
	await frames(10)
	var cs := sh.start(&"crash", p.global_position)
	TestLib.check(cs, "a crash happens (y %.1f, busy %s, cars %d / %d)" % [p.global_position.y, str(sh.event.get("kind", "none")), (Game.vehicles as VehicleManager).list.size(), (Game.vehicles as VehicleManager).cap()])
	if not sh.event.is_empty():
		p.teleport_to(Vector3(sh.event["pos"]) + Vector3(0, 0.3, 0.5))
		await frames(20)
		TestLib.check(sh.event.is_empty() and sh.won == 3, "reaching the driver helps him")
	# a hold-up at a walk-in shop
	var keeper := InteriorCivilian.new()
	host.add_child(keeper)
	keeper.setup(3)
	keeper.activate(&"vendor", p.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	ShopFronts.instance.set("_keeper", keeper)
	cr = prog.credits
	Game.heat = 0.0
	p.fired.emit()
	await frames(4)
	TestLib.check(sh.robbed == 1 and keeper.hands_up and prog.credits > cr and Game.heat >= 0.5, "a shot beside a walk-in shop's keeper is a hold-up: he ducks and pays (+%d CR, heat %.1f)" % [prog.credits - cr, Game.heat])
	# a witness
	sh.reset()
	Game.heat = 0.0
	var crowd: Object = Game.world.ambient.crowd
	p.teleport_to(Vector3(Game.SPAWN.x, 0.3, Game.SPAWN.z))
	await frames(240)
	Game.add_heat(1.0)
	await frames(4)
	TestLib.check(not sh.witness.is_empty() and crowd.filming() >= 1, "somebody stops and films the hero")
	var rises: Array[float] = []
	var last := [Game.heat]
	var spy := func(h2: float) -> void:
		if h2 > float(last[0]) + 0.05:
			rises.append(h2 - float(last[0]))
		last[0] = h2
	Game.heat_changed.connect(spy)
	var waited := 0
	for k in 4:                                    # (a witness may be scared off by something else in the street, which is the way to stop the call: then the next one films)
		while waited < 600 * (k + 1) and not sh.witness.is_empty():
			await frames(20)
			waited += 20
		if sh.calls > 0:
			break
		sh.set("_call_cd", 0.0)
		sh.find_witness(p.global_position)
	Game.heat_changed.disconnect(spy)
	TestLib.check(sh.calls == 1 and not rises.is_empty(), "and calls the Authority (calls %d, heat rose by %s, state %s, witness %s)" % [sh.calls, str(rises), Game.state, str(sh.witness)])
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	# the story is kept
	Game.heat = 0.0
	var spot := p.global_position
	Game.state = &"paused"
	await frames(5)
	prog.save_file()
	Game.state = &"menu"
	await frames(20)
	TestLib.check(await finger(&"continue"), "the title offers CONTINUE")
	await frames(120)
	TestLib.check(not FreeRoam.on and Game.state != &"menu" and hud.campaign_owns_goal() and hud.objective_text() != "FREE ROAM", "CONTINUE goes on with the story (%s, %s)" % [camp.state, hud.objective_text()])
	# w149 checker: and the first job of a profile that has only roamed so far really comes by itself
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	var tries := 0
	var board := (Game.missions as Missions).board
	var scenes: PackedStringArray = []
	while tries < 120 and not (board.is_running() or camp.state != &"idle") :
		await frames(20)
		tries += 1
		if Game.state == &"cutscene" and Cinematics.instance.active:          # a scene of the story: the player taps it away
			if not Cinematics.instance.active_id in scenes:
				scenes.append(Cinematics.instance.active_id)
			Cinematics.instance.skip()
	await frames(20)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	TestLib.check((board.is_running() or camp.state != &"idle") and String(camp.hud_line()) != "", "the first job of the story starts by itself after that (campaign %s, board %s %s, \"%s\", scenes %s, state %s)" % [camp.state, board.state, str(board.active.get("title", "")), camp.hud_line(), str(scenes), Game.state])
