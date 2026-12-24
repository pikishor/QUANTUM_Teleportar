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
		await _advance(h, w, tw, str(item[1]))
		await _scene(h, w, tw, str(item[1]))
	w.close()


## STAGED: the steps before the verb's own are walked over by setting the hero down on their waypoint (or into the car they ask for), the runner's own rules complete them.
func _advance(h: Node, w, tw, what: String) -> void:
	var k: CampaignRunner = w._camp()
	var vm := Game.vehicles as VehicleManager
	for tries in 8:
		var ready := false
		if what == "gate" or what == "spray":
			for g: Dictionary in tw.gates:
				ready = ready or g["kind"] == StringName(what)
		elif what == "ram":
			ready = k.state == &"active" and k.kind == &"chase" and k.car != null
		else:
			ready = k.state == &"active" and k.kind == &"convoy_intercept" and k._nearest_moving_car() != null
		if ready:
			return
		var p := Game.player as Player
		var wp := k.waypoint()
		if k._take_the_car() and p.vehicle == null:
			vm.enter(k._chase_car)
		elif wp.has("pos") and p.vehicle == null:
			await w.pr.L.tp((wp["pos"] as Vector3) + Vector3(0.0, 0.5, 0.0), 0.0)
		elif wp.has("pos"):
			(p.vehicle as Vehicle).global_position = (wp["pos"] as Vector3) + Vector3(0.0, 0.5, 0.0)
		for i in 150:
			await h.get_tree().physics_frame
		print("advance %s try %d: kind %s state %s step %d gates %d" % [what, tries, k.kind, k.state, k.step_index, tw.gates.size()])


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
	var back := 30.0 if target == null else 14.0
	var heading := atan2(-dir.x, -dir.z)
	if (Game.player as Player).vehicle != null:
		vm.exit_vehicle()
	var car := vm.spawn_parked(&"sports", at - dir * back + Vector3(0.0, 0.3, 0.0), heading)
	if car == null:                                                   # every slot in use: a standing car is moved instead
		for v: Vehicle in vm.list:
			if is_instance_valid(v) and v.active and not v.dead and not v.wreck and not v.ai and v.craft == null and v != k.car and not k.convoy.has(v):
				car = v
				break
		if car == null:
			TestLib.check(false, "%s: no car to use" % what)
			return
		car.global_position = at - dir * back + Vector3(0.0, 0.3, 0.0)
	car.rotation.y = heading
	car.heading = heading
	for i in 60:                                                      # (an exit still under way refuses the next ENTER)
		if (Game.player as Player).vehicle == car:
			break
		if (Game.player as Player).vehicle == null:
			(Game.player as Player).global_position = car.global_position + car.global_basis.x * 2.0
			vm.enter(car)
		await h.get_tree().physics_frame
	for i in 4:
		await h.get_tree().physics_frame
	car.global_position = at - dir * back + Vector3(0.0, 0.3, 0.0)
	var speed := 14.0 if target == null else 24.0
	car.vel = car.forward() * speed
	car.speed = speed
	var gas: Vector2 = L.fg.button(&"move_forward")
	if gas != Vector2.INF:
		L.fg.down(7, gas)
	var n0: int = tw.passed + tw.sprays + tw.rams + tw.chains
	var shot := 0
	if what == "chain":
		target.damage(target.max_hp * 0.93)
	for i in 420:
		await h.get_tree().physics_frame
		var goal := target.global_position if target != null and is_instance_valid(target) else at      # the wheel is held on it
		var d := goal - car.global_position
		d.y = 0.0
		if d.length() > 2.0:
			car.rotation.y = atan2(-d.x, -d.z)
			car.heading = car.rotation.y
			car.vel = d.normalized() * speed
			car.speed = speed
		var to := Vector2(car.global_position.x - at.x, car.global_position.z - at.z).length()
		if target == null and shot == 0 and to < 17.0:
			shot = 1
			await w.pr.shot("%s_approach" % what)
		if target != null and is_instance_valid(target) and shot == 0 and car.global_position.distance_to(target.global_position) < 12.0:
			shot = 1
			await w.pr.shot("%s_approach" % what)
		if tw.passed + tw.sprays + tw.rams + tw.chains > n0:
			await w.pr.shot("%s_hit" % what)
			for j in 5:
				await h.get_tree().physics_frame
			await w.pr.shot("%s_after" % what)
			break
	if gas != Vector2.INF:
		L.fg.up(7)
	TestLib.check(tw.passed + tw.sprays + tw.rams + tw.chains > n0, "%s happened on the frame run" % what)
	vm.exit_vehicle()
