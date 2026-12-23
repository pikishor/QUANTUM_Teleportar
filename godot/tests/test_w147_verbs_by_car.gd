extends RefCounted
## w147-missions checker: a FOOT job whose place is reached AT THE WHEEL still gets its device. The device was placed only when the step began with the hero on foot, so a player who
## drove to HACK, DEFEND or BOSS-LITE never saw it.
##   B<type>0 the step begins while he sits in the car (set-up: the car is put on the ring), nothing stands in the street yet
##   B<type>1 [old fails] EXIT by a real finger: the device stands in the street
## W147C_OLD=1: B1 fails (the code before the fix). Run: tools/test.sh tests/test_w147_verbs_by_car.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w147_jobs_lib.gd")
const JOBS := {&"hack": &"relay", &"boss": &"siphon", &"defend": &"pylon"}


func run(h: Node) -> void:
	var w = await Lib.boot(h, "bycar")
	TestLib.check(w != null, "B0 the phone HUD")
	if w == null:
		return
	var L = w.pr.L
	var vm := Game.vehicles as VehicleManager
	var k := (Game.missions as Missions).campaign
	for t: StringName in JOBS:
		var ok: bool = await w.start(t, Vector3(14.0, 0.5, 120.0), str(t))
		TestLib.check(ok and k.kind == &"reach", "B%s the card by finger starts the job (step %s)" % [t, k.kind])
		if not ok:
			continue
		vm._fixed_n += 1
		var car := vm.spawn_parked(&"sedan", L.p.global_position + Vector3(4.0, 0.0, 0.0), 0.0)
		vm._count_fixed()
		TestLib.check(car != null, "B%s a car" % t)
		if car == null:
			continue
		await L.f(3)
		vm.enter(car)                                        # set-up: the seat, and the car on the ring
		await L.f(10)
		car.global_position = Vector3(k.pos.x, car.global_position.y, k.pos.z)
		for i in 60:
			if k.kind != &"reach" and k.state == &"active":
				break
			await w.m.gs(0.1)
		await L.f(10)
		TestLib.check(k.kind != &"reach" and L.p.vehicle != null and w.device(JOBS[t]).is_empty(), "B%s0 step %s begins at the wheel, no device yet" % [t, k.kind])
		await w._exit_by_finger()
		await L.f(20)
		TestLib.check(L.p.vehicle == null and not w.device(JOBS[t]).is_empty(), "B%s1 [old fails] out of the car by finger, its %s stands in the street" % [t, JOBS[t]])
	w.close()
