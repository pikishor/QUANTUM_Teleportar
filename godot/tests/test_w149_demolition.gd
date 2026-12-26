extends RefCounted
## w149-play DEMOLITION brings down something big. The real main scene as a phone (844x390); the job is played from the card to the result card by REAL fingers (walk with the stick,
## FIRE on the drums of the first tower, PULSE on the second), nothing teleported, completed or damaged by the test.
##   T1 [old fails] each site has a fuel tower 19 m tall standing over its stack
##   T2 [old fails] rounds in the drums (by finger) start the chain: the tower topples flat (more than 80 degrees) and lands
##   T3 [old fails] the landing finishes the site
##   T4 [old fails] the job ends paid with both towers felled
## W149P_OLD=1 (no tower): all four fail. Frames: C_SHOTS=<dir> under xvfb (w149demo_*.jpg), C_Q=0|1|2.   Run: tools/test.sh tests/test_w149_demolition.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")
const Tower := preload("res://scripts/missions/fuel_tower.gd")
const STAND := 15.0


func run(h: Node) -> void:
	var w = await Lib.boot(h, "w149demo")
	TestLib.check(w != null, "T0 the phone HUD")
	if w == null:
		return
	var tw = (Game.missions as Missions).board.twists
	var L = w.pr.L
	var p := L.p as Player
	if not await w.start(&"demolition", Vector3(14.0, 0.5, 120.0), "demo"):
		TestLib.check(false, "T0 the card starts the job")
		return
	var k: CampaignRunner = w._camp()
	var felled0: int = Tower.felled
	var seen := 0
	var flat := 0
	var done_by_fall := 0
	for site in 2:
		var tower = null
		for i in 120:
			await h.get_tree().physics_frame
			tower = tw.standing_tower()
			if tower != null:
				break
		if tower == null:
			break
		seen += 1
		var step := k.step_index
		var at: Vector3 = tower.global_position
		var t0: float = w.m.clock
		var frame := 0
		var shot_far := false
		var side := 1.0
		var still := 0.0
		while is_instance_valid(tower) and tower.state == &"stand" and w.m.clock - t0 < 70.0:
			if Game.state != &"play":
				await L.f(4)
				continue
			var d := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length()
			if not shot_far and d < 36.0:
				shot_far = true
				w.m._face(at, 0.05)
				await w.shot("site%d_a_tower" % site)
			if d > STAND or not w.m._sees(at + Vector3(0.0, 1.2, 0.0)):
				w.m._fire(false)
				var from := p.global_position
				w.m._face(w.m._next_corner(at), 0.12)
				L.fg.stick(Vector2(0.0, -1.0))
				await w.m.gs(0.25)
				still = still + 0.25 if Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length() < 0.15 else 0.0
				if still >= 1.0:
					side = -side
					L.fg.stick(Vector2(0.95 * side, -0.3))
					await w.m.gs(0.9)
					still = 0.0
				continue
			L.fg.stick(Vector2.ZERO)
			await w.pr.aim(at + Vector3(0.0, 1.2, 0.0))
			if site == 0:
				w.m._fire(true)                                    # the first one is shot down
			else:
				var disc: Vector2 = L.fg.button(&"pulse")           # the second is pulsed (if the disc is out of reach, shot too)
				if disc != Vector2.INF and d < 14.0:
					L.fg.down(7, disc)
					await w.m.gs(0.2)
					L.fg.up(7)
				else:
					w.m._fire(true)
			await w.m.gs(0.15)
		w.m._fire(false)
		L.fg.stick(Vector2.ZERO)
		if not is_instance_valid(tower) or tower.state == &"stand":
			break
		var t1: float = w.m.clock
		while is_instance_valid(tower) and tower.state != &"down" and w.m.clock - t1 < 8.0:
			await w.pr.aim(at + tower.fall_dir * 6.0 + Vector3(0.0, 5.0, 0.0))
			await w.m.gs(0.35)
			frame += 1
			await w.shot("site%d_b_fall%d" % [site, frame])
		if is_instance_valid(tower) and tower.state == &"down" and tower.angle > deg_to_rad(80.0):
			flat += 1
		await w.m.gs(1.2)
		await w.shot("site%d_c_down" % site)
		if not (w._board().is_running() and k.step_index == step):
			done_by_fall += 1
	TestLib.check(seen == 2, "T1 [old fails] a tower stood at each site (%d of 2)" % seen)
	TestLib.check(flat == 2 and Tower.felled - felled0 == 2, "T2 [old fails] rounds (site 1) and PULSE (site 2) brought the towers down flat (%d, felled %d)" % [flat, Tower.felled - felled0])
	TestLib.check(done_by_fall == 2, "T3 [old fails] each landing finished its site (%d of 2)" % done_by_fall)
	var card: Dictionary = await w.m.wait_card(20.0)
	await w.shot("card")
	var b: MissionBoard = w._board()
	TestLib.check(seen == 2 and not b.is_running() and bool(b.last_result.get("ok", false)) and bool(card.get("open", false)),
			"T4 [old fails] the job ended paid by finger: ok %s, card %s" % [b.last_result.get("ok", false), card.get("open", false)])
	w.close()
