extends RefCounted
## w149-play THE DRIVING JOBS ARE SEEN FROM FAR. The real main scene as a phone (844x390): each job is taken from its card by a REAL finger. (Set-up, not play: the walk
## steps before the marked step are skipped by teleport, and for R5 a car is set moving behind the target.)
##   R1 [old fails] DELIVERY: each quantum gate sends a beam into the sky, with arrows on the road into it
##   R2 [old fails] HIJACK: the respray bay has its beam
##   R3 [old fails] CHASE: an arrow and a ring over the fleeing car
##   R4 [old fails] CONVOY: one over every car still moving
##   R5 [old fails] the arrow turns green when the hero's car closes at ram speed
##   R6 [old fails] DESTROY VEHICLE: the quantum charge on its road has its beam
## W149P_OLD=1: none of it. Frames: C_SHOTS=<dir> under xvfb (w149road_*.jpg), C_Q=0|1|2.   Run: tools/test.sh tests/test_w149_road_marks.gd
const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "w149road")
	TestLib.check(w != null, "R0 the phone HUD")
	if w == null:
		return
	var god_was: bool = TestMode.god
	TestMode.god = true
	var L = w.pr.L
	var p := L.p as Player
	var tw = (Game.missions as Missions).board.twists
	for row: Array in [[&"courier", &"way", "R1"], [&"hijack", &"way", "R2"], [&"chase", &"ram", "R3"], [&"convoy", &"ram", "R4"], [&"vehicle", &"way", "R6"]]:
		var t: StringName = row[0]
		if not await w.start(t, Vector3(11.0, 0.5, 300.0) if t == &"hijack" else Vector3(14.0, 0.5, 120.0), str(t)):
			TestLib.check(false, "%s [old fails] the card starts %s" % [row[2], t])
			continue
		var k: CampaignRunner = w._camp()
		var lm: Node3D = null
		for i in 8:                                        # set-up: skip the steps before the one with the device
			for j in (6 if t == &"vehicle" else 40):
				await h.get_tree().physics_frame
				lm = tw.marks_big
				if lm != null and lm.kind == row[1]:
					break
			if lm != null and lm.kind == row[1]:
				break
			if t == &"hijack" and p.vehicle == null:
				await _board_a_car(L, p)
				continue
			var at: Vector3 = k.pos
			if t == &"vehicle" and k.car != null and is_instance_valid(k.car):
				tw._key = ""                                   # set-up: the charge sprung while the card closed; it is laid again ahead of the car
				continue
			if at.is_finite():
				if p.vehicle != null:
					(p.vehicle as Vehicle).global_position = Vector3(at.x, at.y + 0.5, at.z)
				else:
					await L.tp(Vector3(at.x, at.y + 0.5, at.z), 0.0)
		var kind: StringName = lm.kind if lm != null else &""
		print("%s step %d %s %s, in a car %s, road devices %d" % [t, k.step_index, k.kind, k.state, p.vehicle != null, tw.gates.size()])
		var want_n := 1
		if t == &"courier":
			want_n = 2
		elif t == &"convoy":
			want_n = k.convoy.filter(func(c: Vehicle) -> bool: return is_instance_valid(c) and not c.dead and not k.stopped.has(c)).size()
		TestLib.check(kind == row[1] and lm.marks == want_n and want_n >= 1, "%s [old fails] %s: %s with %d marks (%d wanted)" % [row[2], t, kind, lm.marks if lm != null else 0, want_n])
		# the frame: the hero 28 m short of the first mark on its own road, looking along it (set-up)
		var goal := Vector3.INF
		var along := Vector3.ZERO
		if t == &"chase" and k.car != null and is_instance_valid(k.car):
			goal = k.car.global_position
			along = k.car.forward()
		elif t == &"convoy" and not k.convoy.is_empty():
			goal = k.convoy[0].global_position
			along = k.convoy[0].forward()
		elif not tw.gates.is_empty():
			goal = tw.gates[0]["pos"]
			along = (tw.gates[0]["node"] as Node3D).global_transform.basis.z
		if goal.is_finite():
			var from := goal - along * (20.0 if row[1] == &"ram" else 28.0)
			from.y = goal.y + 0.3
			if p.vehicle == null:
				await L.tp(from, L.yaw_to(from, goal))
			else:
				var car := p.vehicle as Vehicle
				car.global_position = from
				car.heading = atan2(-along.x, -along.z)
				car.rotation.y = car.heading
				car.vel = Vector3.ZERO
				car.speed = 0.0
			await L.f(4)
		await w.shot(str(t))
		if t == &"chase" and k.car != null and is_instance_valid(k.car):
			await _ram_ready(h, L, p, k, lm)
		w._board().abandon()
		(Game.enemies as EnemyManager).clear()
		Game.heat = 0.0
		if p.vehicle != null:
			(Game.vehicles as VehicleManager).exit_vehicle()
		await L.f(20)
		TestLib.check(lm == null or lm.kind == &"", "%s the marks leave with the job" % row[2])
	TestMode.god = god_was
	w.close()


func _board_a_car(L, p: Player) -> void:
	var vm := Game.vehicles as VehicleManager
	DemoMenu.spawn_vehicle(&"sedan")
	for i in 10:
		await L.f(2)
	var best: Vehicle = null
	for v: Vehicle in vm.list:
		if is_instance_valid(v) and v.kind == &"sedan" and (best == null or v.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = v
	if best != null:
		vm.enter(best)
		await L.f(10)


func _ram_ready(h: Node, L, p: Player, k: CampaignRunner, lm: Node3D) -> void:
	if p.vehicle == null:
		await _board_a_car(L, p)
	var car := p.vehicle as Vehicle
	var green := false
	for i in 30:
		if car == null or not is_instance_valid(k.car):
			break
		var f := k.car.forward()
		car.global_position = k.car.global_position - f * 14.0
		car.heading = atan2(-f.x, -f.z)
		car.rotation.y = car.heading
		car.vel = f * (k.car.vel.length() + 18.0)
		car.speed = k.car.vel.length() + 18.0
		await h.get_tree().physics_frame
		if lm.ready_ram:
			green = true
			break
	TestLib.check(green, "R5 [old fails] the arrow turns green as the hero's car closes at ram speed")
