extends RefCounted
## w148-play, frames only (not a test): the driving jobs' verbs at the moment they happen, at 844x390. STAGED: the job is started by its card, then a car is set down a few metres
## short of the gate / bay / target with speed on it and the stick held forward. C_SHOTS=<dir> C_Q=0|1|2 under xvfb.
const TIMEOUT_SECONDS := 900
const Lib := preload("res://tests/w147_jobs_lib.gd")


func run(h: Node) -> void:
	var w = await Lib.boot(h, "v%s" % OS.get_environment("C_Q"))
	TestLib.check(w != null, "boot")
	if w == null:
		return
	var tw = (Game.missions as Missions).board.twists
	for item: Array in [[&"courier", "gate"], [&"hijack", "spray"], [&"chase", "ram"], [&"convoy", "chain"]]:
		if not await w.start(item[0], Vector3(11.0, 0.5, 120.0), str(item[1])):
			TestLib.check(false, "start %s" % item[0])
			continue
		for i in 90:
			await h.get_tree().physics_frame
		await _scene(h, w, tw, str(item[1]))
	w.close()


func _scene(h: Node, w, tw, what: String) -> void:
	var L = w.pr.L
	var vm := Game.vehicles as VehicleManager
	var k: CampaignRunner = w._camp()
	var at := Vector3.INF
	var dir := Vector3.FORWARD
	var target: Vehicle = null
	if what == "gate" or what == "spray":
		for g: Dictionary in tw.gates:
			if g["kind"] == StringName(what):
				at = g["pos"]
				var basis: Basis = (g["node"] as Node3D).global_basis
				dir = basis.z.normalized()
				break
	else:
		target = k.car if what == "ram" else k._nearest_moving_car()
		if target != null:
			at = target.global_position
			dir = target.forward()
	if not at.is_finite():
		TestLib.check(false, "%s: nothing to drive at (kind %s, %d gates)" % [what, k.kind, tw.gates.size()])
		return
	var back := 24.0 if target == null else 14.0
	var heading := atan2(-dir.x, -dir.z)
	var car := vm.spawn_parked(&"sports", at - dir * back + Vector3(0.0, 0.3, 0.0), heading)
	vm.enter(car)
	for i in 4:
		await h.get_tree().physics_frame
	var speed := 14.0 if target == null else 24.0
	car.vel = car.forward() * speed
	car.speed = speed
	L.fg.stick(Vector2(0.0, -1.0))
	var n0: int = tw.passed + tw.sprays + tw.rams + tw.chains
	var shot := 0
	if what == "chain":
		target.damage(target.max_hp * 0.93)
	for i in 420:
		await h.get_tree().physics_frame
		var to := Vector2(car.global_position.x - at.x, car.global_position.z - at.z).length()
		if target == null and shot == 0 and to < 17.0:
			shot = 1
			await w.pr.shot("%s_approach" % what)
		if target != null and is_instance_valid(target) and shot == 0 and car.global_position.distance_to(target.global_position) < 12.0:
			shot = 1
			await w.pr.shot("%s_approach" % what)
		if tw.passed + tw.sprays + tw.rams + tw.chains > n0:
			await w.pr.shot("%s_hit" % what)
			for j in 18:
				await h.get_tree().physics_frame
			await w.pr.shot("%s_after" % what)
			break
		if target != null and is_instance_valid(target) and i % 40 == 39:
			car.vel = (target.global_position - car.global_position).normalized() * speed
	L.fg.stick(Vector2.ZERO)
	TestLib.check(tw.passed + tw.sprays + tw.rams + tw.chains > n0, "%s happened on the frame run" % what)
	vm.exit_vehicle()
