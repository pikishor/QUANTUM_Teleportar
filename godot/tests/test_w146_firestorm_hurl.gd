extends RefCounted
## WAVE 146 FIRESTORM GETS A VERB OF ITS OWN: HURL (score_w145: "FIRESTORM is the existing fight plus a timed fuse ... it reuses the street fight; no new verb for the player").
## The real main scene as a phone (844x390), the FIRESTORM job from the board, the hero put 9 m behind the first fuel truck (set-up); then REAL fingers only (tests/w116_fingers.gd):
## a finger holds GRAB, a swipe turns the view onto the next truck, the finger lets go. NO shot is fired.
##   U1 [old fails] GRAB is on screen 9 m from a sound fuel truck (a street car shows it from 6 m: TouchControls.GRAB_SHOW), and the burn step tells how (the HURL line)
##   U2 the held finger lifts THE TRUCK (HeroVerbs.holding, a vehicle, the job's fuel truck)
##   U3 letting go hurls it toward the view; it lands within reach of the next truck
##   U4 [old fails] where it lands it bursts into flame and lights the truck beside it: at least two fuel trucks torched with 0 shots fired, the step counts them (HUD 2/3)
##   U5 [old fails] the job counts the verb (FirestormSteps.hurled = 1, HeroVerbs.hurls_total + 1) and says so
##   U6 a street car is still not grabbable on a difficulty whose row says cars = 0 (the fuel truck is the only exception)
## W146F_OLD=1 (HeroVerbs.fuel_hurl = false): U1, U4 and U5 fail.
## Run: tools/test.sh tests/test_w146_firestorm_hurl.gd      frames: C_SHOTS=<dir> under xvfb (w146_hurl_*.jpg)
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
var L: Lib
var said: Array[String] = []
var shots := ""


func _shot(name: String) -> void:
	if shots == "":
		return
	await L.f(2)
	await RenderingServer.frame_post_draw
	var img: Image = L.host.get_tree().root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg("%s/w146_hurl_%s.jpg" % [shots, name], 0.88)


func _aim(at: Vector3) -> void:
	var p := L.p
	for k in 6:
		var cam := p.camera_rig.camera
		var d := at - cam.global_position
		var ey := wrapf(atan2(-d.x, -d.z) - p.camera_rig.yaw, -PI, PI)
		var ep := atan2(d.y, Vector2(d.x, d.z).length()) - p.camera_rig.pitch
		if absf(ey) < 0.03 and absf(ep) < 0.04:
			return
		L.fg.look(-ey * 160.0, -ep * 160.0, 3)
		await L.f(2)


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	shots = OS.get_environment("C_SHOTS")
	if OS.get_environment("W146F_OLD") == "1":
		HeroVerbs.fuel_hurl = false
	L = Lib.new()
	await L.start(h)
	var ms := Game.missions as Missions
	var board := ms.board
	var k := ms.campaign
	var was_card := ResultCard.enabled
	ResultCard.enabled = false
	Game.message.connect(func(t: String, _s: float) -> void: said.append(t))
	board.set_take_over(true)
	board.auto_open = false
	Game.start_new_game()
	if Game.story != null:
		(Game.story as Story).skip_cards()
	await L.f(10)
	board.first_pending = false
	k.guide_enabled = false
	await L.tp(Vector3(14.0, 0.5, 120.0), 0.0)
	# U6 first: the difficulty row without cars
	var was_diff := Difficulty.current
	Difficulty.current = 2
	TestLib.check(not HeroVerbs.cars_ok(), "U6 the HARD row has cars = 0 (a street car cannot be grabbed there)")
	Difficulty.current = was_diff
	# the job, set up to its burn step
	var o := board.build(&"firestorm", L.p.global_position)
	var accepted := board.accept_offer(o)
	for i in 240:
		await L.f(1)
		if k.state == &"active":
			break
	var dump_goal: Vector3 = o["pos"]
	var from := L.p.global_position
	var dir := (Vector3(dump_goal.x, 0.0, dump_goal.z) - Vector3(from.x, 0.0, from.z)).normalized()
	said.clear()
	await L.tp(Vector3(dump_goal.x, 0.5, dump_goal.z) - dir * 12.0, Lib.yaw_to(from, dump_goal))
	for i in 240:
		await L.f(1)
		if k.state == &"active" and k.kind == &"smash":
			break
	var fire: FirestormSteps = k.fire
	TestLib.check(accepted and k.kind == &"smash" and fire.trucks.size() == 3, "the FIRESTORM burn step runs with 3 fuel trucks (%s)" % k.hud_line())
	if fire.trucks.size() < 3:
		await L.finish()
		return
	(Game.enemies as EnemyManager).clear()                  # set-up: the guards are the shooting test's business (test_w145_mission_touch); this one is about the verb
	var t0 := fire.trucks[0] as Vehicle
	var t1 := fire.trucks[1] as Vehicle
	var a0 := t0.global_position
	var line := Vector3(t1.global_position.x - a0.x, 0.0, t1.global_position.z - a0.z).normalized()
	var stand := a0 - line * 9.0
	await L.tp(Vector3(stand.x, 0.5, stand.z), Lib.yaw_to(stand, a0))
	L.p.camera_rig.reset_view(Lib.yaw_to(stand, a0), -0.05)
	await L.f(20)
	var shots0: int = L.p.weapon.shots_fired
	var hurls0 := HeroVerbs.hurls_total
	var tc := L.fg.tc
	var grab_at := L.fg.button(&"grab")
	var dist := Lib.flat(L.p.global_position, a0)
	await _shot("0_grab_shown")
	TestLib.check(grab_at != Vector2.INF and said.any(func(x: String) -> bool: return x == FirestormSteps.HURL_SAY),
		"U1 [old fails] GRAB is on screen %.1f m from a sound fuel truck (shown %s; a street car shows it from %.0f m) and the step says how: %s" % [dist, grab_at != Vector2.INF, TouchControls.GRAB_SHOW, str(said)])
	# U2 hold GRAB: the truck rises
	var verbs: HeroVerbs = L.p.verbs
	L.p.energy = maxf(L.p.energy, 100.0)
	if grab_at != Vector2.INF:
		L.fg.down(6, grab_at)
	await L.secs(0.45)
	var held_truck: bool = verbs.holding and verbs.held_kind == &"vehicle" and verbs.get(&"_held") == t0
	TestLib.check(held_truck, "U2 a finger held on GRAB lifts the fuel truck (holding %s, kind %s)" % [verbs.holding, verbs.held_kind])
	await _shot("1_lifted")
	# U3 turn the view onto the next truck (a swipe of another finger) and let go
	await _aim(t1.global_position + Vector3(0.0, 4.5, 0.0))
	await L.secs(0.1)
	var throws0 := verbs.throws
	L.fg.up(6)
	await L.secs(0.35)
	await _shot("2_thrown")
	var landed := false
	for i in 200:
		await L.f(1)
		if verbs.impacts > 0 and not verbs.holding and verbs.throws > throws0:
			landed = true
			if verbs.get(&"_flights") != null and (verbs.get(&"_flights") as Array).is_empty():
				break
	var land_d := Lib.flat(t0.global_position, t1.global_position) if is_instance_valid(t0) else -1.0
	TestLib.check(verbs.throws > throws0 and landed and land_d >= 0.0 and land_d <= HeroVerbs.HURL_TORCH + 2.0,
		"U3 letting go hurls it: thrown %s, landed %s, %.1f m from the next truck" % [verbs.throws > throws0, landed, land_d])
	await L.secs(0.4)
	await _shot("3_impact")
	await L.secs(1.0)
	await _shot("4_burning")
	var lit := fire.torched_count()
	var shot_n: int = L.p.weapon.shots_fired - shots0
	TestLib.check(lit >= 2 and shot_n == 0 and fire.is_torched(t1),
		"U4 [old fails] the hurled truck lit the line: %d of 3 fuel trucks torched (the next one %s) with %d shots fired; HUD '%s'" % [lit, fire.is_torched(t1), shot_n, k.hud_line()])
	TestLib.check(fire.hurled == 1 and HeroVerbs.hurls_total == hurls0 + 1 and said.any(func(x: String) -> bool: return x.contains("HURLED")),
		"U5 [old fails] the job counts the verb: hurled %d, hurls %d -> %d" % [fire.hurled, hurls0, HeroVerbs.hurls_total])
	print("  w146 hurl: stood %.1f m from the truck, GRAB at %s, lifted %s, landed %.1f m from the next one, %d of 3 torched, %d shots, HUD '%s'" % [dist, grab_at, held_truck, land_d, lit, shot_n, k.hud_line()])
	if board.is_running():
		board.abandon()
	ResultCard.enabled = was_card
	HeroVerbs.fuel_hurl = true
	await L.finish()
