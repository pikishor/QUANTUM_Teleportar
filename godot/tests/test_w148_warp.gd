extends RefCounted
## w148-play: WARP, the air jobs' own verb, in the real game by REAL fingers.
##   V1 (tests/test_w148_warp_race.gd) AIR RACE flown from its card to the pad with a second thumb that taps the WARP disc on the long straights (the disc is on screen without MORE): finished, paid, at least one WARP
##   V2 staged (a gunship set down in the air, a bandit of the dogfight kind on its way, a missile on its tail): one tap: the bandit is hurt by the wake and the missile has lost it
## W148P_OLD=1 (no pulse): V1 (no disc, no warp) and V2 fail. Frames: C_SHOTS=<dir> C_Q=0|1|2 under xvfb.
const TIMEOUT_SECONDS := 140
const Jobs := preload("res://tests/w147_jobs_lib.gd")
const FINGER := 7


func run(h: Node) -> void:
	var w = await Jobs.boot(h, "warp")
	TestLib.check(w != null, "V0 the phone HUD")
	if w == null:
		return
	await play(h, w)
	w.close()


func play(h: Node, w) -> void:
	await _wake(h, w)
	await _gates(h, w)


## V3 a finger on PULSE beside an energy barrier (the puzzle round a safe) drops it, and a blackout kills every gate of one.
func _gates(h: Node, w) -> void:
	var L = w.pr.L
	var p := L.p as Player
	var pz := QuantumPuzzles.build(h, 2, p.global_position + Vector3(0.0, 0.0, -6.0), Vector3(0.0, 0.0, 1.0))
	p.pulse.cool = 0.0
	var disc := Vector2.INF
	for i in 60:
		await h.get_tree().physics_frame
		pz.tick_live(0.016)
		disc = L.fg.button(&"pulse")
		if i > 20 and disc != Vector2.INF:
			break
	if disc != Vector2.INF:
		L.fg.down(FINGER, disc)
		for i in 8:
			await h.get_tree().physics_frame
			pz.tick_live(0.016)
		L.fg.up(FINGER)
	TestLib.check(disc != Vector2.INF and pz.is_solved(), "V3 [old fails] the disc shows by an energy barrier (%s) and one tap drops it (%s)" % [disc != Vector2.INF, pz.is_solved()])
	pz.queue_free()
	var two := QuantumPuzzles.build(h, 4, p.global_position + Vector3(0.0, 0.0, -6.0), Vector3(0.0, 0.0, 1.0))
	var tw = (Game.missions as Missions).board.twists
	tw.dead_gates(two)
	TestLib.check(two.next_gate().is_empty() and tw.gates_out == 2, "V3 a heist's blackout opens both gates of a two-gate vault (%d)" % tw.gates_out)
	two.queue_free()


func _race(h: Node, w) -> void:
	var board := (Game.missions as Missions).board
	board.world_offers = true
	var site := WorldMissions.site_of(&"air_race", Vector3.ZERO)
	var at := site + Vector3(-6.0, 0.0, -6.0)
	at.y = TerrainHeight.height_at(at.x, at.z) + 0.5
	if not await w.start(&"air_race", at, "race"):
		TestLib.check(false, "V1 the card starts the race")
		return
	var pu := Pulse.of_hero()
	var n0 := pu.warps
	var running := [true]
	_thumb(h, w, running)
	var c0 := (Game.progress as Progress).credits
	var res: Dictionary = await w.fly("race", 300.0)
	running[0] = false
	await w.payoff("race")
	board.world_offers = false
	TestLib.check(bool(res["done"]) and pu.warps - n0 >= 1 and (Game.progress as Progress).credits > c0,
		"V1 [old fails] AIR RACE flown by finger with WARP: done %s in %.0f game s, %d warps, %.0f m flown, fails %s" % [res["done"], res["t"], pu.warps - n0, res["flown"], str(res["fail_list"])])


## The second thumb: nose on the next point and it is far: WARP.
func _thumb(h: Node, w, running: Array) -> void:
	var L = w.pr.L
	var p := L.p as Player
	var shots := 0
	while running[0]:
		await h.get_tree().physics_frame
		var v := p.vehicle as Vehicle
		if Game.state != &"play" or v == null or v.craft == null or not v.craft.airborne or p.pulse.cool > 0.0:
			continue
		var goal: Vector3 = w.m._goal()
		if not goal.is_finite():
			continue
		var to := goal - v.global_position
		var d := Vector2(to.x, to.z).length()
		var err := absf(wrapf(atan2(-to.x, -to.z) - v.heading, -PI, PI))
		if d < Pulse.WARP_DIST + 30.0 or err > 0.08 or absf(to.y) > 25.0:
			continue
		var disc: Vector2 = L.fg.button(&"pulse")
		if disc == Vector2.INF:
			continue
		L.fg.down(FINGER, disc)
		for i in 4:
			await h.get_tree().physics_frame
		if shots < 2:
			shots += 1
			await w.shot("race_warp_%d" % shots)
		L.fg.up(FINGER)


func _wake(h: Node, w) -> void:
	var L = w.pr.L
	var p := L.p as Player
	var vm := Game.vehicles as VehicleManager
	DemoMenu.spawn_vehicle(&"gunship")
	var v: Vehicle = null
	for o: Vehicle in vm.list:
		if is_instance_valid(o) and o.kind == &"gunship":
			v = o
	if v == null:
		TestLib.check(false, "V2 a gunship")
		return
	vm.enter(v)
	v.global_position = Vector3(0.0, 240.0, 60.0)
	v.craft.airborne = true
	v.craft.spool = 1.0
	v.vel = v.forward() * 25.0
	vm._fixed_n += 1
	var b := vm.spawn_parked(&"gunship", v.global_position + v.forward() * 75.0 + v.global_basis.x * 12.0, v.heading)
	if b == null:
		TestLib.check(false, "V2 a bandit")
		return
	b.set_meta(&"air_bandit", true)
	b.set_meta(&"air_puppet", true)
	b.global_position = v.global_position + v.forward() * 75.0 + v.global_basis.x * 12.0
	b.craft.airborne = true
	b.craft.spool = 1.0
	b.max_hp = 400.0
	b.hp = 400.0
	for i in 6:
		await h.get_tree().physics_frame
	AirRockets.launch(b, AirSteps.BANDIT_MISSILE, v.global_position - v.forward() * 160.0, v.forward(), v)
	var pu := Pulse.of_hero()
	pu.cool = 0.0
	for i in 20:                                                    # no job runs here: the disc is in MORE
		await h.get_tree().physics_frame
	if L.fg.button(&"pulse") == Vector2.INF:
		var more: Vector2 = L.fg.button(&"more")
		if more != Vector2.INF:
			L.fg.down(6, more)
			for i in 4:
				await h.get_tree().physics_frame
			L.fg.up(6)
			for i in 6:
				await h.get_tree().physics_frame
	await w.shot("wake_before")
	var hp0 := b.hp
	var from := v.global_position
	var disc: Vector2 = L.fg.button(&"pulse")
	if disc != Vector2.INF:
		L.fg.down(FINGER, disc)
		for i in 4:
			await h.get_tree().physics_frame
		L.fg.up(FINGER)
		for i in 10:
			await h.get_tree().physics_frame
		await w.shot("wake_mid")
		for i in 40:
			await h.get_tree().physics_frame
	var moved := Vector2(v.global_position.x - from.x, v.global_position.z - from.z).length()
	TestLib.check(disc != Vector2.INF and moved > 80.0 and pu.wakes >= 1 and is_instance_valid(b) and b.hp <= hp0 - 60.0 and pu.shaken >= 1,
		"V2 [old fails] one tap: %.0f m, the wake took %.0f hp off the bandit, %d missile(s) lost the craft" % [moved, hp0 - (b.hp if is_instance_valid(b) else hp0), pu.shaken])
	vm.exit_vehicle()
	for o: Vehicle in [v, b]:
		if is_instance_valid(o):
			vm._release(o)
	vm._count_fixed()
	await L.tp(Vector3(0.0, 0.5, 60.0), 0.0)
