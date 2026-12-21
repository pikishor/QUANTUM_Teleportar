extends RefCounted
## WAVE 146 A CAR TO A PLACE, BY FINGER (the first hour's story chapter 2, BORROWED WHEELS, is "take a car to Rivet's garage": the hour's fingers drive it with
## tests/w146_wheel_lib.gd; this is that driver alone, on the real city as a phone, real touch events, no god mode).
##   D1 the hero sits in a car (set-up) and the touch layout shows the GAS
##   D2 GAS by one finger and the stick by the thumb take the car along the streets to a ring 10 m wide about 230 m away (two blocks and a corner) in 90 s
##   D3 the car arrives in one piece (hull 40 % or more) and the hero is still seated
## Run: tools/test.sh tests/test_w146_finger_drive.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")
const Wheel := preload("res://tests/w146_wheel_lib.gd")


func run(h: Node) -> void:
	h.get_tree().root.size = Vector2i(844, 390)
	var L := Lib.new()
	await L.start(h)
	Game.set_quality(0)
	Game.force_touch = true
	TestMode.god = false
	var p := L.p
	var vm := Game.vehicles as VehicleManager
	await L.secs(1.0)
	var from := PlayerUtil.nearest_street(p.global_position)
	var car := vm.spawn_parked(&"sedan", from + Vector3(0.0, 0.3, 0.0), 0.0)
	if car == null:
		car = vm.starter
	TestLib.check(car != null, "D0 set-up: a car")
	if car == null:
		return
	await L.f(10)
	vm.enter(car)                                             # set-up: the seat (ENTER by finger: tests/test_w146_enter_room.gd)
	await L.f(30)
	TestLib.check(p.vehicle == car and L.fg.button(&"move_forward") != Vector2.INF, "D1 the hero sits in the %s and the GAS is on the screen" % car.kind)
	var goal := PlayerUtil.nearest_street(car.global_position + Vector3(160.0, 0.0, 170.0))
	var route := CampaignSteps.street_route(car.global_position, goal)
	var route_m := 0.0
	for i in range(1, route.size()):
		route_m += route[i - 1].distance_to(route[i])
	var clock := [0.0]
	var tick := func() -> void: clock[0] += 1.0 / 60.0
	h.get_tree().physics_frame.connect(tick)
	var res: Dictionary = await Wheel.drive(L.fg, p, func() -> Vector3: return goal, func() -> bool: return Lib.flat(car.global_position, goal) > 10.0, func() -> float: return clock[0], L.secs, 90.0)
	h.get_tree().physics_frame.disconnect(tick)
	var left := Lib.flat(car.global_position, goal) if is_instance_valid(car) else 999.0
	TestLib.check(str(res["why"]) == "done" and left <= 10.5, "D2 GAS and the stick by finger: the car is %.1f m from the goal (ring 10 m) after %.0f s and %.0f m driven (the street route is %.0f m, %d points); ended by: %s; backed off %d times" % [
		left, clock[0], float(res["dist"]), route_m, route.size(), res["why"], int(res["backs"])])
	TestLib.check(bool(res["seated"]) and float(res["hp"]) >= 0.4, "D3 the car arrives in one piece: hull %.0f %%, the hero seated %s" % [float(res["hp"]) * 100.0, res["seated"]])
