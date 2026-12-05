extends RefCounted
## w138-vehicles (docs/sprint/score_w137.md, Vehicles), part A. The real main scene as a phone (Game.force_touch, 844x390), REAL FINGERS (tests/w116_fingers.gd:
## InputEventScreenTouch / Drag through Input.parse_input_event) for every walk, ENTER and pedal; the set-up (parking a vehicle, a wall, the hero's start spot) is by hand.
##  #1 test_w138_approach_kept   LOW: the cap is held by protected cars (the starter, a contract's held car) and a police car wants a slot while the hero walks up to a parked car:
##                               the car he walks to stays, a finger on ENTER seats him in it [old fails: the slot hunt sent that very car back to the pool]
##  #2 test_w138_skiff_river      (LOW, then MED) a HOVER SKIFF on the river floats on the water, the hero walks to it, ENTER and GAS by finger: it skims off with him in it [old fails: on the bed 1.9 m down, 0 m]
##  #3 test_w138_bike_wall        a bike nosed into a wall with GAS held by a finger backs out by itself (BACKING OUT) [old fails: pinned at 0 km/h]
##  #3 test_w138_tank_sightline   a tank with a block behind it that the high spring arm clears: the chase lens is never behind the block, the tank is on screen [old fails]
## W138V_OLD=1 (vehicles) / W138CAM_OLD=1 (camera): the wave 137 code. Run: tools/test.sh tests/test_w138_vehicles_a.gd

const TIMEOUT_SECONDS := 140
const Lib := preload("res://tests/w120_reach_lib.gd")

var L: Lib
var vm: VehicleManager
var p: Player
var walls: Array[Node] = []


func run(h: Node) -> void:
	L = Lib.new()
	h.get_tree().root.size = Vector2i(844, 390)
	await L.start(h)
	Game.set_quality(0)
	for n in h.get_tree().root.find_children("*", "AutoQuality", true, false):
		(n as AutoQuality).enabled = false
	vm = Game.vehicles as VehicleManager
	p = L.p
	for part: Callable in [_approach_kept, _skiff_river, _bike_wall, _tank_sightline]:
		_reset()
		await part.call()
		await _leave()
	# checker: the critic saw the skiff fault on MED as well ("not seated"): the same finger run on the MED tier
	tier = "MED"
	Game.set_quality(1)
	_reset()
	await _skiff_river()
	await _leave()
	Game.set_quality(0)
	await L.finish()


func _reset() -> void:
	Game.heat = 0.0
	if Wanted.current != null:
		Wanted.current.reset()
	L.fg.up_all()


func _leave() -> void:
	L.fg.up_all()
	if p.vehicle != null:
		vm.exit_vehicle()
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)
	vm.ride = null
	vm._count_fixed()
	for w in walls:
		if is_instance_valid(w):
			w.queue_free()
	walls.clear()
	Game.heat = 0.0
	await L.f(4)


## Set-up: every car but the starter back to the pool (the streaming filled the cap while the hero was put down).
func _clear_cars() -> void:
	for v in vm.list.duplicate():
		if v != vm.starter:
			vm._release(v)


## A building-like block on the world layer (its shape is named like a city building's, so the camera treats it as a facade).
func _wall(center: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "W138Block"
	b.collision_layer = Game.L_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "BuildingW138"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	L.main.add_child(b)
	b.global_position = center
	walls.append(b)
	return b


func _enter_by_finger(car: Vehicle, limit := 10.0) -> bool:
	await L.walk(car.global_position, limit, 2.6)
	for i in 60:
		if L.fg.button_label(&"interact") == "ENTER":
			break
		await L.f(1)
	await L.press(&"interact")
	await L.f(20)
	return p.vehicle == car


# --- #1 --------------------------------------------------------------------------------------------------------------------------

func _approach_kept() -> void:
	await _leave()
	var spot := Vector3(12.0, 0.5, 40.0)
	await L.tp(spot, 0.0)
	var fwd := Vector3(-sin(p.camera_rig.yaw), 0.0, -cos(p.camera_rig.yaw))
	_clear_cars()
	var car := vm.spawn_parked(&"sedan", spot + fwd * 10.0, p.camera_rig.yaw + PI * 0.5)
	TestLib.check(car != null, "[#1] a parked car 10 m in front of the hero")
	if car == null:
		return
	var far := [Vector3(12.0, 0.5, 120.0), Vector3(-60.0, 0.5, 40.0), Vector3(90.0, 0.5, 40.0), Vector3(12.0, 0.5, -40.0)]
	var k := 0
	while vm.list.size() < vm.cap() and k < far.size():
		var held := vm.spawn_parked(&"van", far[k], 0.0)
		if held != null:
			held.set_meta(&"hold", true)                  # a contract's / a roam event's car: no slot hunt may take it
		k += 1
	TestLib.check(vm.list.size() >= vm.cap(), "[#1] the LOW cap is full (%d of %d), every other car is protected" % [vm.list.size(), vm.cap()])
	# the hero walks toward the car; a police car (heat) hunts a slot on the way
	L.fg.stick(Vector2(0.0, -1.0))
	await L.secs(0.8)
	Game.heat = 3.0
	vm._free_slot()                                        # the slot hunt of a patrol / cop / spawn point (spawn_patrol, spawn_cop, _tick_spawn_points)
	vm.spawn_patrol()
	await L.secs(0.6)
	L.fg.stick(Vector2.ZERO)
	TestLib.check(car.active and car.visible and vm.list.has(car), "[#1] the car he walks to is still there after the police hunted a slot (active %s, visible %s) [old fails]" % [car.active, car.visible])
	var seated := car.active and await _enter_by_finger(car)
	TestLib.check(seated, "[#1] a finger on ENTER seats him in that car, not in another (in %s) [old fails]" % p.vehicle)
	for v in vm.list:
		if v.has_meta(&"hold"):
			v.remove_meta(&"hold")


var tier := "LOW"


func _ck2(ok: bool, msg: String) -> void:
	TestLib.check(ok, "[#2 %s] %s" % [tier, msg])


# --- #2 --------------------------------------------------------------------------------------------------------------------------

func _skiff_river() -> void:
	var ri := 0
	var bw := 0.0
	var at := 0
	for i in WaterLayout.paths.size():
		var hw: PackedFloat32Array = WaterLayout.paths[i]["hw"]
		var mid := hw.size() / 2
		if hw.size() > 4 and hw[mid] > bw:
			bw = hw[mid]
			ri = i
			at = mid
	var rp: Dictionary = WaterLayout.paths[ri]
	var pos: Vector2 = (rp["pos"] as PackedVector2Array)[at]
	var dir: Vector2 = (rp["dir"] as PackedVector2Array)[at]
	var side := Vector2(-dir.y, dir.x)
	var hw0: float = (rp["hw"] as PackedFloat32Array)[at]
	var bank := pos + side * (hw0 + 3.0)
	var start := Vector3(bank.x, maxf(TerrainHeight.height_at(bank.x, bank.y), 0.0) + 0.5, bank.y)
	var boat_at := pos + side * maxf(hw0 - 3.0, 0.0)
	var surf := WaterLayout.surface_at(boat_at.x, boat_at.y)
	var bpos := Vector3(boat_at.x, surf + 0.3, boat_at.y)
	await L.tp(start, Lib.yaw_to(start, bpos))
	_clear_cars()
	var car := vm.spawn_parked(&"skiff", bpos, atan2(-dir.x, -dir.y))
	_ck2(car != null, "a skiff on the %s" % rp["name"])
	if car == null:
		return
	await L.f(20)
	_ck2(car.global_position.y > surf - 0.3, "the skiff floats at the water line (y %.2f, water %.2f, bed %.2f) [old fails]" % [car.global_position.y, surf, TerrainHeight.height_at(boat_at.x, boat_at.y)])
	var seated := await _enter_by_finger(car, 12.0)
	_ck2(seated, "the hero walks to it and a finger on ENTER seats him (label '%s') [old fails]" % L.fg.button_label(&"interact"))
	if not seated:
		return
	var p0 := car.global_position
	var gas := L.fg.press(5, &"move_forward")
	await L.secs(4.0)
	L.fg.up(5)
	var moved := Lib.flat(car.global_position, p0)
	var w := WaterLayout.surface_at(car.global_position.x, car.global_position.z)
	_ck2(gas and moved > 15.0 and p.vehicle == car, "GAS by finger: it skims %.0f m with him still in it (in %s) [old fails]" % [moved, p.vehicle])
	_ck2(w == TerrainHeight.NO_WATER or car.global_position.y > w - 0.3, "and stays on top of the water (y %.2f, water %.2f) [old fails]" % [car.global_position.y, w])


# --- #3 bike ---------------------------------------------------------------------------------------------------------------------

func _bike_wall() -> void:
	var spot := Vector3(12.0, 0.5, 40.0)
	await L.tp(spot + Vector3(3.0, 0.0, 0.0), 0.0)
	_clear_cars()
	var bike := vm.spawn_parked(&"bike", spot, 0.0)
	TestLib.check(bike != null, "[#3] a bike on the street")
	if bike == null:
		return
	var f := bike.forward()
	var wall_at := bike.global_position + f * 4.5
	_wall(Vector3(wall_at.x, 2.0, wall_at.z), Vector3(10.0, 4.0, 1.0))
	await L.f(4)
	vm.enter(bike)                                         # set-up: seated (the ENTER finger is covered by #1 / #2)
	await L.f(10)
	var w0 := bike.wedge_count
	L.fg.press(5, &"move_forward")
	var best := 0.0
	var touched := false
	for i in 24:
		await L.secs(0.25)
		var d := (wall_at - bike.global_position).dot(f)
		if d < 2.0:
			touched = true
		if touched:
			best = maxf(best, d)
	L.fg.up(5)
	TestLib.check(touched, "[#3] GAS by finger drives the bike into the wall")
	TestLib.check(bike.wedge_count > w0 and best > 2.2, "[#3] nosed into the wall with GAS held it backs out by itself (BACKING OUT %d times, %.1f m off the wall at best) [old fails]" % [bike.wedge_count - w0, best])


# --- #3 tank camera --------------------------------------------------------------------------------------------------------------

func _tank_sightline() -> void:
	var spot := Vector3(12.0, 0.5, 40.0)
	await L.tp(spot + Vector3(5.0, 0.0, 0.0), 0.0)
	_clear_cars()
	var tank := vm.spawn_parked(&"tank", spot, 0.0)
	TestLib.check(tank != null, "[#3] a tank on the street")
	if tank == null:
		return
	var back := -tank.forward()
	var block := tank.global_position + back * 7.5
	_wall(Vector3(block.x, 3.25, block.z), Vector3(12.0, 6.5, 2.0))       # a low block behind it: the arm from the pivot 5.6 m up passes over it, the line to the tank does not
	await L.f(4)
	vm.enter(tank)
	await L.secs(2.0)
	var cam := p.camera_rig.camera
	var tgt := tank.global_position + Vector3(0.0, 1.6, 0.0)
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, tgt, Game.L_WORLD)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	var blocked := not hit.is_empty() and hit["collider"] is Node and (hit["collider"] as Node).name == &"W138Block"
	var sp := cam.unproject_position(tgt)
	var vps := cam.get_viewport().get_visible_rect().size
	var on_screen := not cam.is_position_behind(tgt) and sp.x > 0.0 and sp.x < vps.x and sp.y > 0.0 and sp.y < vps.y * 0.92
	TestLib.check(not blocked, "[#3] nothing stands between the tank chase lens and the tank (lens %s, hit %s) [old fails]" % [cam.global_position.snapped(Vector3.ONE * 0.1), hit.get("position", "-")])
	TestLib.check(on_screen, "[#3] the tank is in the picture (screen %s of %s; tilt %.2f pitch %.2f fov %.0f cam pitch %.2f)" % [sp.snapped(Vector2.ONE), vps, p.camera_rig._los_tilt, p.camera_rig.pitch, cam.fov, cam.global_rotation.x])
