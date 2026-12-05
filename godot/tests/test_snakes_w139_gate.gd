extends RefCounted
## w139-snakes (docs/sprint/snakes_spec.md row 7 / 3.6): THE SNAKE GATES of the TEST GROUNDS' snake course, on the real main scene as an 844x390 phone, START by a REAL FINGER
## (tests/touch_audit_lib.gd taps).
##   gates   every gate is a coiled QUANTUM SNAKE (a body of the hero's SnakeSwarm: no draw call more) biting its own tail; the NEXT gate's jaw is open, the others' shut
##   arrow   with the camera turned away from the next gate an edge arrow points at it; facing it, the arrow goes
##   count   passing a gate counts it; the passed gate shuts and dims, the next one opens
##   medal   the strip shows the par while the clock runs, and the medal and the par at DONE
## W139_OLD=1 = the old course (every check marked [old fails] fails). Run: tools/test.sh tests/test_snakes_w139_gate.gd
const TIMEOUT_SECONDS := 140
const Audit := preload("res://tests/touch_audit_lib.gd")
const D := preload("res://scripts/testarea/test_area_data.gd")
var A: Audit


func _ck(ok: bool, text: String) -> bool:
	TestLib.check(ok, text)
	return ok


func _lum(c: Color) -> float:
	return c.r + c.g + c.b


func run(h: Node) -> void:
	A = Audit.new()
	A.quiet = true
	Sfx.muted = true
	if not _ck(await A.boot(h, "w139g"), "the phone scene boots (touch HUD, player, progress)"):
		await A.shutdown()
		return
	if Encounters.current != null:
		Encounters.current.enabled = false
	var ta := TestArea.instance
	if not _ck(ta != null, "the test grounds exist"):
		await A.shutdown()
		return
	await A.to_root(&"play")
	ta.go_station(&"snake")                                          # set-up: at the snake kiosk (GO by finger: test_testarea_w131_b)
	await A.until(func() -> bool: return ta.station == &"snake" and ta.buttons.has("snake_start"), 120)
	var btn := ta.buttons.get("snake_start") as Button
	if btn != null:
		await A.tap(btn.get_global_rect().get_center())
	await A.pframes(6)
	_ck(ta.run == &"snake", "START THE COURSE by finger starts the snake course (%s)" % ta.run)
	var n := D.snake_gates().size()
	var gs: Array = (ta.get("gate_snakes") as Array).duplicate() if ta.get("gate_snakes") != null else []
	_ck(gs.size() == n, "every gate is a coiled snake: %d of %d [old fails]" % [gs.size(), n])
	_ck(ta.run_text().contains("PAR"), "the strip shows the par while the clock runs (%s) [old fails]" % ta.run_text().replace("\n", " / "))
	await A.pframes(20)
	if gs.size() == n:
		var g0: SnakeSwarm.Body = gs[0]
		var g1: SnakeSwarm.Body = gs[1]
		var c0 := Vector3(D.CENTRE.x + D.snake_gates()[0].x, D.DECK_Y + D.snake_gates()[0].z, D.CENTRE.y + D.snake_gates()[0].y)
		var ring_ok := true
		for pt: Vector3 in g0.pts:
			if absf(pt.distance_to(c0) - D.snake_gates()[0].w) > 1.2:
				ring_ok = false
		var gap: float = (g0.pts[g0.pts.size() - 1] as Vector3).distance_to(g0.pts[0])
		_ck(ring_ok and gap < D.snake_gates()[0].w * 0.7 and not g0.dead and SnakeSwarm.current.bodies.has(g0), "gate 1 is a ring of snake round the gate, its head at its own tail (%.1f m apart) [old fails]" % gap)
		_ck(g0.mouth > 0.5 and g1.mouth < 0.1, "the NEXT gate's jaw is open (%.2f), the others are shut (%.2f) [old fails]" % [g0.mouth, g1.mouth])
	# the arrow: turned away from the next gate, then facing it
	var p := Game.player as Player
	var cg := Vector3(D.CENTRE.x + D.snake_gates()[0].x, D.DECK_Y + D.snake_gates()[0].z, D.CENTRE.y + D.snake_gates()[0].y)
	var to := cg - p.global_position
	var face := atan2(-to.x, -to.z)
	p.yaw = face + PI
	p.camera_rig.reset_view(face + PI, 0.0)
	await A.pframes(10)
	_ck(ta.get("arrow_shown") == true, "turned away from the next gate, an edge arrow points at it [old fails]")
	p.yaw = face
	p.camera_rig.reset_view(face, 0.0)
	p.camera_rig.aim_at(cg)
	await A.pframes(10)
	var cam := p.get_viewport().get_camera_3d()
	var on_screen := cam != null and not cam.is_position_behind(cg) and p.get_viewport().get_visible_rect().has_point(cam.unproject_position(cg))
	_ck(on_screen and ta.get("arrow_shown") == false, "facing it, the gate is in the frame and the arrow goes (on screen %s)" % on_screen)
	# pass the gates
	var g := D.snake_gates()[0]
	p.teleport_to(Vector3(D.CENTRE.x + g.x, D.DECK_Y + g.z, D.CENTRE.y + g.y))      # set-up: the hero flies through gate 1 (the swing is test_swing's subject)
	p.velocity = Vector3.ZERO
	await A.pframes(20)
	_ck(ta.next_i == 1, "passing gate 1 counts it (%d)" % ta.next_i)
	if gs.size() == n:
		var a0: SnakeSwarm.Body = gs[0]
		var a1: SnakeSwarm.Body = gs[1]
		_ck(a0.mouth < 0.3 and a1.mouth > 0.5 and _lum(a0.color) < _lum(a1.color) * 0.5, "gate 1 shuts and dims (mouth %.2f, light %.2f), gate 2 opens (mouth %.2f, light %.2f) [old fails]" % [a0.mouth, _lum(a0.color), a1.mouth, _lum(a1.color)])
	for i in range(1, n):
		var gi := D.snake_gates()[i]
		p.teleport_to(Vector3(D.CENTRE.x + gi.x, D.DECK_Y + gi.z, D.CENTRE.y + gi.y))
		p.velocity = Vector3.ZERO
		await A.pframes(16)
	await A.pframes(6)
	var t := ta.run_text()
	_ck(ta.next_i == n and t.contains("DONE") and t.contains("BEST"), "after the last gate the strip says DONE with the time and the best (%s)" % t.replace("\n", " / "))
	_ck(t.contains("PAR") and (t.contains("GOLD") or t.contains("SILVER") or t.contains("BRONZE")), "and the medal against the par (%s) [old fails]" % t.replace("\n", " / "))
	ta.end_run()
	await A.pframes(4)
	var left := 0
	for b: SnakeSwarm.Body in gs:
		if SnakeSwarm.current != null and SnakeSwarm.current.bodies.has(b):
			left += 1
	_ck(gs.size() == n and left == 0, "END: the gate snakes go (%d left) [old fails]" % left)
	ta.leave()
	await A.shutdown()
