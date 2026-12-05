extends RefCounted
## w139-vehicles (docs/sprint/score_w138.md, Vehicles: "the 7th (van) was pooled before the hero reached it. On the 8th (quad), ENTER took a passing vael_patrol while the quad
## stood 17 m away", after a helicopter flight raised the heat). The real main scene as a phone (Game.force_touch, 844x390), LOW, police heat on, REAL FINGERS
## (tests/w116_fingers.gd: InputEventScreenTouch / Drag through Input.parse_input_event) for every walk and every ENTER; the set-up (parking a car, the police car beside the
## hero, the shove of a ram) is by hand.
##  #1 _shoved_target    the cap is full of protected cars, the hero walks to a parked van; a police ram shoves the van (over 1.5 m/s) while the police hunt a slot:
##                       the van stays and a finger on ENTER seats him in it [old fails: a moving car was not "the standing car he walks to", it went back to the pool]
##  #2 _nearer_bystander another standing car is nearer to the hero (beside him) than the van he walks to, the cap is over-filled (the critic's probe set-up) and trimmed:
##                       the van he walks to stays, the bystander goes [old fails: the keep fell on the nearest car, the van was trimmed]
##  #3 _patrol_passes    he walks to a parked quad, a chasing Vael patrol drives through his reach: a finger on the ENTER slot does not put him in the patrol; he walks
##                       on and ENTER seats him in the quad [old fails: ENTER took the patrol]
##  #4 _patrol_only      no other car in range: a finger on ENTER takes the moving police car (the hijack still works; passes on the old code too)
##  #5 _patrol_car_behind (checker) a car stands 15 m BEHIND him (he does not walk or look to it): a finger on ENTER still takes the moving police car beside him
##                       (passes on the wave 138 code; failed on the first wave 139 code, where any driverless car within 25 m switched the hijack off)
## W139V_OLD=1: the wave 138 code. Run: tools/test.sh tests/test_w139_vehicles.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player
var spot := Vector3(12.0, 0.5, 40.0)


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	vm = Game.vehicles as VehicleManager
	p = L.p
	for part: Callable in [_shoved_target, _nearer_bystander, _patrol_passes, _patrol_only, _patrol_car_behind]:
		await _leave()
		await part.call()
	await _leave()
	await L.finish()


func _leave() -> void:
	L.fg.up_all()
	Game.heat = 0.0
	if Wanted.current != null:
		Wanted.current.reset()
	if p.vehicle != null:
		vm.exit_vehicle()
	_clear_cars()
	vm.ride = null
	vm._count_fixed()
	await L.f(4)


func _clear_cars() -> void:
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)


func _fwd() -> Vector3:
	return Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))


## Set-up: protected cars (a contract's / a roam event's held car) far away until the cap is full.
func _fill_held() -> void:
	var far := [Vector3(12.0, 0.5, 120.0), Vector3(-60.0, 0.5, 40.0), Vector3(90.0, 0.5, 40.0), Vector3(12.0, 0.5, -40.0), Vector3(-60.0, 0.5, 120.0), Vector3(90.0, 0.5, 120.0)]
	var k := 0
	while vm.list.size() < vm.cap() and k < far.size():
		var held := vm.spawn_parked(&"van", far[k], 0.0)
		if held != null:
			held.set_meta(&"hold", true)
		k += 1


func _unhold() -> void:
	for v in vm.list:
		if v.has_meta(&"hold"):
			v.remove_meta(&"hold")


func _police_off() -> void:
	Game.heat = 0.0
	for v in vm.list.duplicate():
		if v.patrol and not v.driver_is_player:
			vm._release(v)


func _enter_by_finger(car: Vehicle, limit := 10.0) -> bool:
	await L.walk(car.global_position, limit, 2.6)
	for i in 60:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	await L.press(&"interact")
	await L.f(20)
	return p.vehicle == car


## Set-up: a chasing Vael patrol beside the hero.
func _patrol_beside() -> Vehicle:
	var pc := vm._acquire(&"vael_patrol")
	var side := _fwd().cross(Vector3.UP)
	pc.activate(p.global_position + side * 3.1, p.camera_rig.yaw)
	pc.chasing = true
	vm.list.append(pc)
	return pc


var pin_n := 0
var pin_fast := 0


## Set-up: the patrol drives beside the hero, inside ENTER's reach, at 5 m/s for `frames` physics frames.
func _pin(pc: Vehicle, frames: int) -> void:
	var side := _fwd().cross(Vector3.UP)
	for i in frames:
		Game.heat = 3.0
		if pc.active and not pc.driver_is_player:
			pc.chasing = true
			pc.global_position = Vector3(p.global_position.x, pc.global_position.y, p.global_position.z) + side * 3.1
			pc.rotation.y = p.camera_rig.yaw
			pc.speed = 5.0
		await L.host.get_tree().physics_frame
		pin_n += 1
		if absf(pc.speed) > 1.5 and pc.edge_distance(p.global_position) <= VehicleSpecs.ENTER_REACH + 0.6:
			pin_fast += 1


# --- #1 --------------------------------------------------------------------------------------------------------------------------

func _shoved_target() -> void:
	await L.tp(spot, 0.0)
	_clear_cars()
	var car := vm.spawn_parked(&"van", spot + _fwd() * 10.0, p.camera_rig.yaw + PI * 0.5)
	TestLib.check(car != null, "[#1] a parked van 10 m in front of the hero")
	if car == null:
		return
	_fill_held()
	TestLib.check(vm.list.size() >= vm.cap(), "[#1] the LOW cap is full (%d of %d), every other car is protected" % [vm.list.size(), vm.cap()])
	Game.heat = 3.0
	L.fg.stick(Vector2(0.0, -1.0))                          # the left thumb: he walks to the van
	await L.secs(0.8)
	Game.heat = 3.0
	await L.f(1)
	car.speed = 6.0                                         # a police ram shoves the van: it rolls
	vm._free_slot()                                         # ... and the police hunt a slot in the same moment (spawn_patrol / spawn_cop / a spawn point)
	vm.spawn_patrol()
	TestLib.check(car.active and vm.list.has(car), "[#1] the shoved van he walks to is still there after the police hunted a slot (active %s) [old fails]" % car.active)
	car.speed = 6.0
	vm._fixed_n += 1                                        # the critic's probe set-up: one car over the cap, then the trim of the streaming pass
	vm._count_fixed()
	vm._trim_to_cap()
	TestLib.check(car.active and vm.list.has(car), "[#1] ... and after the trim to the cap [old fails]")
	await L.secs(0.4)
	L.fg.stick(Vector2.ZERO)
	_police_off()
	var seated := car.active and await _enter_by_finger(car)
	TestLib.check(seated, "[#1] a finger on ENTER seats him in that van (in %s) [old fails]" % p.vehicle)
	_unhold()


# --- #2 --------------------------------------------------------------------------------------------------------------------------

func _nearer_bystander() -> void:
	await L.tp(spot, 0.0)
	_clear_cars()
	var side := _fwd().cross(Vector3.UP)
	var by := vm.spawn_parked(&"sedan", spot + side * 4.5, p.camera_rig.yaw)
	if by == null:                                          # the cap is the starter alone: the bystander is one over it, as the critic's probe spawns
		vm._fixed_n += 1
		by = vm.spawn_parked(&"sedan", spot + side * 4.5, p.camera_rig.yaw)
	_fill_held()
	vm._fixed_n += 1                                        # the critic's probe: `vm._fixed_n += 1`, spawn_parked, `_count_fixed()`: the new car stands over the cap
	var car := vm.spawn_parked(&"van", spot + _fwd() * 10.0, p.camera_rig.yaw + PI * 0.5)
	vm._count_fixed()
	TestLib.check(car != null and by != null, "[#2] a van 10 m ahead, a sedan 4.5 m beside the hero")
	if car == null or by == null:
		return
	TestLib.check(vm.list.size() > vm.cap(), "[#2] the cap is over-filled (%d of %d)" % [vm.list.size(), vm.cap()])
	TestLib.check(L.flat(by.global_position, p.global_position) < L.flat(car.global_position, p.global_position), "[#2] the sedan is nearer to him than the van")
	L.fg.stick(Vector2(0.0, -1.0))                          # he walks to the van
	await L.secs(0.5)
	vm._trim_to_cap()
	await L.secs(0.5)                                       # (and the streaming pass trims by itself)
	L.fg.stick(Vector2.ZERO)
	TestLib.check(car.active and vm.list.has(car), "[#2] the van he walks to is still there after the trim (active %s; the sedan beside him: %s) [old fails]" % [car.active, by.active])
	var seated := car.active and await _enter_by_finger(car)
	TestLib.check(seated, "[#2] a finger on ENTER seats him in the van (in %s) [old fails]" % p.vehicle)
	_unhold()


# --- #3 --------------------------------------------------------------------------------------------------------------------------

func _patrol_passes() -> void:
	await L.tp(spot, 0.0)
	_clear_cars()
	vm._fixed_n += 1
	var quad := vm.spawn_parked(&"quad", spot + _fwd() * 17.0, p.camera_rig.yaw + PI * 0.5)
	vm._count_fixed()
	TestLib.check(quad != null, "[#3] a parked quad 17 m in front of the hero")
	if quad == null:
		return
	Game.heat = 3.0
	L.fg.stick(Vector2(0.0, -1.0))                          # he walks to the quad
	await L.secs(0.5)
	var pc := _patrol_beside()
	pin_n = 0
	pin_fast = 0
	await _pin(pc, 12)
	for i in 30:                                            # the context slot settles on ENTER after 0.25 s with a car in reach
		if L.fg.button_label(&"interact") != "":
			break
		await _pin(pc, 1)
	TestLib.check(pin_fast * 2 > pin_n, "[#3] a chasing Vael patrol drives through his reach (moving and in reach in %d of %d frames), the quad is %.1f m away" % [pin_fast, pin_n, L.flat(quad.global_position, p.global_position)])
	var lab := L.fg.button_label(&"interact")
	var sent := L.fg.press(6, &"interact")                  # a finger on the context slot (when it is on screen)
	await _pin(pc, 6)
	L.fg.up(6)
	await _pin(pc, 14)
	L.fg.stick(Vector2.ZERO)
	TestLib.check(p.vehicle != pc, "[#3] the finger on ENTER (label '%s', finger down %s) did not put him in the passing patrol (in %s) [old fails]" % [lab, sent, p.vehicle])
	TestLib.check(quad.active and vm.list.has(quad), "[#3] the quad he walks to is still there")
	if p.vehicle != null:
		vm.exit_vehicle()
	if vm.list.has(pc):
		vm._release(pc)
	_police_off()
	await L.f(4)
	var seated := quad.active and await _enter_by_finger(quad, 14.0)
	TestLib.check(seated, "[#3] he walks on and a finger on ENTER seats him in the quad (in %s)" % p.vehicle)


# --- #4 --------------------------------------------------------------------------------------------------------------------------

func _patrol_only() -> void:
	await L.tp(spot, 0.0)
	_clear_cars()
	var near := 0
	for v in vm.list:
		if L.flat(v.global_position, p.global_position) < VehicleManager.APPROACH_LOSE:
			near += 1
	TestLib.check(near == 0, "[#4] no other car within %.0f m of the hero" % VehicleManager.APPROACH_LOSE)
	Game.heat = 3.0
	var pc := _patrol_beside()
	await _pin(pc, 12)
	for i in 50:                                            # the context slot settles on ENTER after 0.25 s with a car in reach
		if L.fg.button_label(&"interact") != "":
			break
		await _pin(pc, 1)
	var lab := L.fg.button_label(&"interact")
	var sent := L.fg.press(6, &"interact")
	await _pin(pc, 6)
	L.fg.up(6)
	await _pin(pc, 14)
	TestLib.check(p.vehicle == pc, "[#4] the only car in range is the moving police car: a finger on ENTER (label '%s', finger down %s) takes it (in %s)" % [lab, sent, p.vehicle])


# --- #5 (checker) ----------------------------------------------------------------------------------------------------------------

func _patrol_car_behind() -> void:
	await L.tp(spot, 0.0)
	_clear_cars()
	vm._fixed_n += 1
	var back := vm.spawn_parked(&"sedan", spot - _fwd() * 15.0, p.camera_rig.yaw + PI * 0.5)
	vm._count_fixed()
	TestLib.check(back != null, "[#5] a parked sedan 15 m behind the hero")
	if back == null:
		return
	Game.heat = 3.0
	var pc := _patrol_beside()
	await _pin(pc, 12)
	for i in 50:
		if L.fg.button_label(&"interact") != "":
			break
		await _pin(pc, 1)
	var lab := L.fg.button_label(&"interact")
	var sent := L.fg.press(6, &"interact")
	await _pin(pc, 6)
	L.fg.up(6)
	await _pin(pc, 14)
	TestLib.check(p.vehicle == pc, "[#5] a car stands behind him, he does not aim for it: a finger on ENTER (label '%s', finger down %s) takes the moving police car (in %s)" % [lab, sent, p.vehicle])
