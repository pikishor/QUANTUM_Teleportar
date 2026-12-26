extends RefCounted
## w149-play DOGFIGHT with WARP, the card to the bandits' end by REAL fingers on the real city as a phone (844x390). The same run proves the UP/DOWN rocker and the kill spectacle.
## Set-up (not play): the jet the job parks on the strip is put in the air 500 m short of the bandits' zone (the take-off roll is test_air_w126's). From there only fingers: the stick turns
## toward the nearest bandit, UP / DOWN hold its height, FIRE is held on the guns, AIM (the missiles) tapped with the nose on, PULSE (WARP) tapped when it is far ahead.
##   D1 PAUSE, MISSIONS and the card by finger start DOGFIGHT and the hero is in the jet
##   D2 [old fails] UP and DOWN are one rocker plate in the air (two discs less), and a finger on each half climbs and dives the jet
##   D3 WARP by finger: at least one jump of 80 m or more
##   D4 every bandit is shot down by finger; [old fails] each one broke apart (shards and shock rings)
##   D5 the last step by finger: flown back to the airport, the job is paid
## W149P_OLD=1: D2's plate and D4's break-up fail. Frames: C_SHOTS=<dir> under xvfb, C_Q=0|1|2.
## Run: timeout 900 godot --headless --path . res://tests/runner.tscn -- --test=res://tests/test_w149_dogfight.gd --timeout=600
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "w149dog")
	TestLib.check(w != null, "D0 the phone HUD")
	if w == null:
		return
	var L = w.pr.L
	var p := L.p as Player
	var board := (Game.missions as Missions).board
	board.world_offers = true
	var site: Vector3 = WorldSites.airport()["strip"] + Vector3(14.0, 0.0, 0.0)
	site.y = TerrainHeight.height_at(site.x, site.z) + 0.5
	var started: bool = await w.start(&"air_dogfight", site, "dog")
	var k: CampaignRunner = w._camp()
	if started:
		var heli: Vehicle = k.ws.provided[0] if not k.ws.provided.is_empty() else null
		for i in 120:
			if heli != null:
				break
			await h.get_tree().physics_frame
			heli = k.ws.provided[0] if not k.ws.provided.is_empty() else null
		if heli != null:
			await w.j._enter(heli, 40.0)
	var v := p.vehicle as Vehicle
	TestLib.check(started and v != null and v.cls == &"plane", "D1 the card by finger starts DOGFIGHT, ENTER boards the jet (%s)" % ("none" if v == null else str(v.kind)))
	if v == null or v.craft == null:
		board.world_offers = false
		w.close()
		return
	for i in 240:                                     # step 2 starts when the hero is aboard
		if k.kind == &"air_task" and not k.air.bandits.is_empty():
			break
		await h.get_tree().physics_frame
	var zone: Vector3 = k.pos
	var from := zone + Vector3(0.0, 0.0, 500.0)
	v.global_position = from
	v.heading = atan2(-(zone.x - from.x), -(zone.z - from.z))
	v.craft.airborne = true
	v.craft.spool = 1.0
	v.craft.lever = 1.0
	v.speed = 55.0
	v.vel = v.forward() * 55.0
	(Game.vehicles as VehicleManager)._fixed_n += 1
	await L.f(20)
	await w.shot("air")
	# D2 the rocker
	var tc: TouchControls = w.m.a.tc
	var rocker: Rect2 = tc.rocker
	var y0 := v.global_position.y
	w.j._hold_vert(&"jump")
	await w.m.gs(1.5)
	var y1 := v.global_position.y
	w.j._hold_vert(&"crouch")
	await w.m.gs(2.5)
	var y2 := v.global_position.y
	w.j._hold_vert(&"")
	var up: Vector2 = L.fg.button(&"jump")
	var dn: Vector2 = L.fg.button(&"crouch")
	TestLib.check(rocker.has_area() and rocker.has_point(up) and rocker.has_point(dn) and y1 > y0 + 3.0 and y2 < y1 - 3.0,
		"D2 [old fails] UP and DOWN are one rocker %s; UP climbed %.0f m, DOWN dived %.0f m" % [str(rocker.size), y1 - y0, y1 - y2])
	# D3 / D4 the fight
	var pu := Pulse.of_hero()
	var warps0: int = pu.warps
	var shat0: int = Spectacle.shatters
	var kills0: int = k.air.kills
	var need: int = k.air.bandits.size()

	var t0: float = w.m.clock
	var t_missile := 0.0
	var far_jump := 0.0
	var shots := 0
	var firing := false
	while k.kind == &"air_task" and not k.air.bandits.is_empty() and w.m.clock - t0 < 200.0:
		if Game.state == &"dead":
			await w.m._respawn_by_finger()
			continue
		if Game.state != &"play" or p.vehicle == null:
			await L.f(4)
			continue
		v = p.vehicle as Vehicle
		var b: Vehicle = null
		for o: Vehicle in k.air.bandits:
			if b == null or o.global_position.distance_squared_to(v.global_position) < b.global_position.distance_squared_to(v.global_position):
				b = o
		var bp := b.global_position
		var d := Vector2(bp.x - v.global_position.x, bp.z - v.global_position.z).length()
		var lead := bp + b.vel * clampf(d / 400.0, 0.0, 1.0)
		var err := wrapf(atan2(-(lead.x - v.global_position.x), -(lead.z - v.global_position.z)) - v.heading, -PI, PI)
		var dy := lead.y - v.global_position.y
		# throttle back near him (a jet at full speed overshoots and swings wide), full ahead when he is far
		L.fg.stick(Vector2(clampf(-err * 2.2, -1.0, 1.0), 0.7 if d < 170.0 else -0.8))
		w.j._hold_vert(&"jump" if dy > 8.0 else (&"crouch" if dy < -8.0 else &""))
		if absf(err) < 0.35 and d < 420.0:
			if not firing:
				firing = L.fg.press(6, &"fire")
		elif firing:
			L.fg.up(6)
			firing = false
		if absf(err) < 0.4 and d < 600.0 and w.m.clock - t_missile > 2.0:
			t_missile = w.m.clock
			var aim: Vector2 = L.fg.button(&"aim")
			if aim != Vector2.INF:
				L.fg.down(8, aim)
				await w.m.gs(0.1)
				L.fg.up(8)
		if d > 90.0 and absf(err) < 0.14 and absf(dy) < 25.0 and pu.cool <= 0.0:       # the jump goes THROUGH him: the wake is a weapon
			var disc: Vector2 = L.fg.button(&"pulse")
			if disc == Vector2.INF:
				var more: Vector2 = L.fg.button(&"more")
				if more != Vector2.INF:
					L.fg.down(9, more)
					await w.m.gs(0.1)
					L.fg.up(9)
					await w.m.gs(0.1)
					disc = L.fg.button(&"pulse")
			if disc != Vector2.INF:
				var was := v.global_position
				L.fg.down(7, disc)
				await w.m.gs(0.3)
				await w.shot("warp_%d" % (pu.warps - warps0))
				await w.m.gs(0.4)
				L.fg.up(7)
				far_jump = maxf(far_jump, v.global_position.distance_to(was))
		if k.air.kills - kills0 > shots:
			shots = k.air.kills - kills0
			await w.shot("kill_%d" % shots)
		await w.m.gs(0.1)
	if firing:
		L.fg.up(6)
	w.j._lift_all()
	L.fg.stick(Vector2.ZERO)
	TestLib.check(pu.warps - warps0 >= 1 and far_jump >= 80.0, "D3 WARP by finger: %d jumps, the longest %.0f m" % [pu.warps - warps0, far_jump])
	TestLib.check(need >= 2 and k.air.kills - kills0 >= need and Spectacle.shatters - shat0 >= need * 3,          # three bursts of shards each
		"D4 [old fails] %d of %d bandits shot down by finger in %.0f game s, %d bursts of shards" % [k.air.kills - kills0, need, w.m.clock - t0, Spectacle.shatters - shat0])
	await w.shot("after")
	# D5 the last step: back to the airport on the stick, to the pay
	var t5: float = w.m.clock
	while board.is_running() and w.m.clock - t5 < 150.0:
		if Game.state == &"dead":
			await w.m._respawn_by_finger()
			continue
		if Game.state != &"play" or p.vehicle == null:
			await L.f(4)
			continue
		v = p.vehicle as Vehicle
		var e5 := wrapf(atan2(-(k.pos.x - v.global_position.x), -(k.pos.z - v.global_position.z)) - v.heading, -PI, PI)
		var agl := VehicleCraft.altitude(v)
		L.fg.stick(Vector2(clampf(-e5 * 2.2, -1.0, 1.0), -0.6))
		w.j._hold_vert(&"jump" if agl < 90.0 else (&"crouch" if agl > 260.0 else &""))
		await w.m.gs(0.15)
	w.j._lift_all()
	L.fg.stick(Vector2.ZERO)
	TestLib.check(not board.is_running() and bool(board.last_result.get("ok", false)), "D5 flown back to the airport by finger: the job is paid (%.0f game s)" % (w.m.clock - t5))
	board.world_offers = false
	w.close()
