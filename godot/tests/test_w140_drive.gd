extends RefCounted
## w140-animation (docs/sprint/score_w139.md: "the tank still reads 0 km/h in every frame", "the MED bike again ends at 0 km/h with BACKING OUT against a car").
## The real main scene as a phone (Game.force_touch, 844x390), REAL FINGERS (tests/w116_fingers.gd) for the walk, ENTER, the stick and GAS; parking the vehicles is by hand.
##  #1 _tank_by_touch  the critic's ride (tests/dev_w135_critic.gd _veh): walk to a parked tank, ENTER, the stick forward (a little right from 2 to 4 s) for 10 s. The tank runs
##                     into a building at 21 m; it backs out by itself and drives on: it moves over the last 3 s [old fails: it stood nosed into the wall at 0 km/h for good]
##  #2 _bike_on_car    the hero's bike, GAS held by finger for 12 s, stick in the middle, into the flank of a parked van 9 m ahead: it never stands under 1 m/s for more
##                     than 2.5 s [old fails: a car's hull never counted for BACKING OUT: the bike crawled along the van for 3.5 s, and later stood on a wall after its back-out]
##  #3 _tank_side      (checker) the side of the tank's back-out: with the stick straight the nose swings to the open side (the side the wall's face looks to), 4 times each way
##                     [W140A_COIN=1, the builder's coin toss, fails: 8 right tosses in a row are 1 in 256; old fails: no back-out at all]
##  #4 _tank_clear     (checker) the critic's ride held for 16 s: the tank is clear of the building and at speed (over 6 m/s) by the end, with 2 BACKING OUT at most
##                     [old fails: 0 km/h on the wall for good]
## W140A_OLD=1: the wave 139 rules. Run: tools/test.sh tests/test_w140_drive.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player
var spot := Vector3(12.0, 0.5, 40.0)


func run(h: Node) -> void:
	seed(20260101)                                                 # w149 set-up: the same traffic and the same side of a back-out every run
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	vm = Game.vehicles as VehicleManager
	p = L.p
	for part: Callable in [_tank_by_touch, _bike_on_car, _tank_side, _tank_clear]:
		await _leave()
		await part.call()
	await _leave()
	await L.finish()


func _leave() -> void:
	L.fg.up_all()
	if p.vehicle != null:
		vm.exit_vehicle()
	Game.heat = 0.0                                                # w149 set-up: the tank now rolls over cars and they blow up, so a part began hunted (police took its bike, an
	if Game.enemies != null:                                       # interceptor stood in its tank's road); every part starts on a calm street, the checks are unchanged
		(Game.enemies as EnemyManager).clear()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	await L.f(4)
	await L.tp(spot, 0.0)


func _fwd() -> Vector3:
	return Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))


func _tank_by_touch() -> void:
	vm._fixed_n += 1
	var tank := vm.spawn_parked(&"tank", spot + _fwd() * 8.0, p.camera_rig.yaw + PI * 0.5)
	vm._count_fixed()
	await L.f(20)
	await L.walk(tank.global_position, 12.0, 3.2)
	for i in 60:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	await L.press(&"interact")
	await L.f(30)
	TestLib.check(p.vehicle == tank, "[#1] a finger on ENTER seats the hero in the tank")
	if p.vehicle != tank:
		return
	var gas := L.fg.press(5, &"move_forward")
	TestLib.check(not gas, "[#1] no GAS in a tank: the stick drives")
	var t := 0.0
	var at7 := Vector3.ZERO
	var top := 0.0
	while t < 10.0:
		await L.secs(0.25)
		t += 0.25
		L.fg.stick(Vector2(0.3 if (t > 2.0 and t < 4.0) else 0.0, -1.0))
		Input.flush_buffered_events()                              # w149 set-up: the stick moves on this physics step, not one later on a busy machine (the ride hung on it)
		if is_equal_approx(t, 7.0):
			at7 = tank.global_position
		if t > 7.0:
			top = maxf(top, absf(tank.speed))
	L.fg.up_all()
	var late := tank.global_position.distance_to(at7)
	print("tank: wedges %d, moved %.1f m in the last 3 s, top %.1f m/s" % [tank.wedge_count, late, top])
	TestLib.check(late > 3.0 and top > 1.5, "[#1] the tank driven by the stick is not left standing on a wall: %.1f m in the last 3 s, top %.1f m/s, %d BACKING OUT [old fails]" % [late, top, tank.wedge_count])


func _bike_on_car() -> void:
	vm._fixed_n += 2
	var yaw := p.camera_rig.yaw
	var van := vm.spawn_parked(&"van", spot + _fwd() * 9.0, yaw + PI * 0.5)       # broadside across the bike's way
	var bike := vm.spawn_parked(&"bike", spot, yaw)
	vm._count_fixed()
	await L.f(10)
	vm.enter(bike)
	await L.f(20)
	TestLib.check(p.vehicle == bike and van != null, "[#2] the hero on a bike, a van parked across his way")
	if p.vehicle != bike:
		return
	bike.heading = yaw
	var gas := L.fg.press(5, &"move_forward")
	TestLib.check(gas, "[#2] GAS is on screen")
	var still := 0.0
	var worst := 0.0
	var p0 := bike.global_position
	for i in 48:
		await L.secs(0.25)
		still = still + 0.25 if absf(bike.speed) < 1.0 else 0.0
		worst = maxf(worst, still)
		if OS.get_environment("TRACE") != "":
			print("  bike %.2f s: %s speed %.1f heading %.2f wedges %d nudge %.2f" % [i * 0.25, bike.global_position.snapped(Vector3.ONE * 0.1), bike.speed, bike.heading, bike.wedge_count, bike._nudge_t])
	L.fg.up_all()
	var gone := bike.global_position.distance_to(p0)
	print("bike: wedges %d, longest stand %.2f s, %.1f m from the start, van at %s" % [bike.wedge_count, worst, gone, van.global_position])
	TestLib.check(worst <= 2.5, "[#2] with GAS held the bike never stands (under 1 m/s) longer than 2.5 s on the van or a wall: longest %.2f s, %d BACKING OUT [old fails]" % [worst, bike.wedge_count])
	TestLib.check(gone > 15.0, "[#2] the bike got away: %.1f m from the start" % gone)


func _seat_tank() -> Vehicle:
	vm._fixed_n += 1
	var tank := vm.spawn_parked(&"tank", spot + _fwd() * 8.0, p.camera_rig.yaw + PI * 0.5)
	vm._count_fixed()
	await L.f(20)
	await L.walk(tank.global_position, 12.0, 3.2)
	for i in 60:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	await L.press(&"interact")
	await L.f(30)
	return tank


func _tank_side() -> void:
	var tank := await _seat_tank()
	TestLib.check(p.vehicle == tank, "[#3] a finger on ENTER seats the hero in the tank")
	if p.vehicle != tank:
		return
	var good := 0
	var backs := 0
	for i in 8:
		var want := 1.0 if i % 2 == 0 else -1.0                      # the wall's face looks to the tank's right, then to its left
		var w0 := tank.wedge_count
		tank._nudge_t = 0.0
		tank._escape_t = 0.0
		tank._since_nudge = 99.0
		tank._wedge_t = 0.0
		for k in 80:                                                 # the stick held straight ahead, the hull on a wall and not moving
			tank.vel = Vector3.ZERO
			tank.speed = 0.0
			tank._world_touch = 0.0
			tank._wall_n = (tank.right() * want * 0.6 - tank.forward() * 0.8).normalized()
			tank.step_drive(1.0 / 60.0, 1.0, 0.0, false)
			if tank.wedge_count > w0:
				break
		if tank.wedge_count > w0:
			backs += 1
			if signf(tank._nudge_steer) == want:
				good += 1
	tank._nudge_t = 0.0
	tank._escape_t = 0.0
	print("tank side: %d back-outs, %d to the open side" % [backs, good])
	TestLib.check(backs == 8 and good == 8, "[#3] a tank on a wall with the stick straight backs out with its nose swung to the open side: %d of %d [coin toss fails]" % [good, backs])


func _tank_clear() -> void:
	var tank := await _seat_tank()
	TestLib.check(p.vehicle == tank, "[#4] a finger on ENTER seats the hero in the tank")
	if p.vehicle != tank:
		return
	var t := 0.0
	var at13 := Vector3.ZERO
	var w0 := tank.wedge_count
	while t < 16.0:
		await L.secs(0.25)
		t += 0.25
		L.fg.stick(Vector2(0.3 if (t > 2.0 and t < 4.0) else 0.0, -1.0))
		Input.flush_buffered_events()                              # w149 set-up: the stick moves on this physics step, not one later on a busy machine (the ride hung on it)
		if is_equal_approx(t, 13.0):
			at13 = tank.global_position
		if OS.get_environment("TRACE") != "":
			print("  tank %.2f s: %s speed %.1f heading %.2f wedges %d" % [t, tank.global_position.snapped(Vector3.ONE * 0.1), tank.speed, tank.heading, tank.wedge_count])
	var v_end := tank.speed
	L.fg.up_all()
	var late := tank.global_position.distance_to(at13)
	print("tank clear: %d BACKING OUT, %.1f m in the last 3 s, %.1f m/s at the end" % [tank.wedge_count - w0, late, v_end])
	TestLib.check(tank.wedge_count - w0 <= 2 and late > 12.0 and v_end > 6.0, "[#4] the tank is clear of the building after 16 s of the stick: %d BACKING OUT, %.1f m in the last 3 s, %.1f m/s at the end [old fails]" % [tank.wedge_count - w0, late, v_end])
